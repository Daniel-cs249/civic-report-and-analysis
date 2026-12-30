import os
import sys
import hashlib
import secrets
import smtplib
from datetime import datetime, timedelta, timezone
from email.message import EmailMessage
from typing import Any

from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, EmailStr
from passlib.context import CryptContext

from database import get_connection

load_dotenv()

app = FastAPI(title="Civic Report & Analysis API")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")

# Standard SMTP configuration (Gmail default)
SMTP_HOST = os.getenv("SMTP_HOST", "smtp.gmail.com")
SMTP_PORT = int(os.getenv("SMTP_PORT", "465"))
SMTP_EMAIL = os.getenv("SMTP_EMAIL")
SMTP_PASSWORD = os.getenv("SMTP_PASSWORD", "").replace(" ", "")

DEV_MODE = os.getenv("DEV_MODE", "false").lower() == "true"

OTP_EXPIRY_SECONDS = 300
MAX_OTP_ATTEMPTS = 5

# Default role_id for regular users (change to 4 if your roles table uses 4 for citizen)
DEFAULT_ROLE_ID = 1

# In-memory storage for OTPs and pending signups
otp_storage: dict[tuple[str, str], dict[str, Any]] = {}
pending_signups: dict[str, dict[str, str]] = {}


# ---------------------------------------------------------
# Pydantic Models
# ---------------------------------------------------------
class SignupRequest(BaseModel):
    name: str
    email: EmailStr
    phone_no: str
    password: str


class VerifySignupOTPRequest(BaseModel):
    email: EmailStr
    otp: str


class LoginRequest(BaseModel):
    email: EmailStr
    password: str


class ForgotPasswordRequest(BaseModel):
    email: EmailStr


class ResetPasswordRequest(BaseModel):
    email: EmailStr
    otp: str
    new_password: str


# ---------------------------------------------------------
# Helpers
# ---------------------------------------------------------
def hash_password(password: str) -> str:
    return pwd_context.hash(password)


def verify_password(plain_password: str, hashed_password: str) -> bool:
    return pwd_context.verify(plain_password, hashed_password)


def generate_otp() -> str:
    return f"{secrets.randbelow(1000000):06d}"


def hash_otp(otp: str) -> str:
    return hashlib.sha256(otp.encode("utf-8")).hexdigest()


def send_otp_email(email: str, otp: str, purpose: str) -> None:
    if not SMTP_EMAIL or not SMTP_PASSWORD:
        raise RuntimeError("SMTP_EMAIL or SMTP_PASSWORD missing in .env")

    message = EmailMessage()
    message["Subject"] = f"Your Civic Connect {purpose} OTP"
    message["From"] = SMTP_EMAIL
    message["To"] = email
    message.set_content(
        f"Civic Connect Verification\n\n"
        f"Your OTP for {purpose} is: {otp}\n"
        f"This code expires in 5 minutes."
    )

    if SMTP_PORT == 465:
        with smtplib.SMTP_SSL(SMTP_HOST, SMTP_PORT, timeout=15) as server:
            server.login(SMTP_EMAIL, SMTP_PASSWORD)
            server.send_message(message)
    else:
        with smtplib.SMTP(SMTP_HOST, SMTP_PORT, timeout=15) as server:
            server.ehlo()
            server.starttls()
            server.ehlo()
            server.login(SMTP_EMAIL, SMTP_PASSWORD)
            server.send_message(message)


def store_and_send_otp(email: str, purpose: str) -> str:
    otp = generate_otp()
    key = (email.lower(), purpose)

    otp_storage[key] = {
        "otp_hash": hash_otp(otp),
        "expires_at": datetime.now(timezone.utc) + timedelta(seconds=OTP_EXPIRY_SECONDS),
        "attempts": 0,
    }

    print(f"\n>>> OTP for {email} ({purpose}): {otp} <<<\n", file=sys.stderr, flush=True)

    if not DEV_MODE:
        try:
            send_otp_email(email, otp, purpose)
        except Exception as e:
            print(f"SMTP ERROR: {repr(e)}", file=sys.stderr, flush=True)
            raise HTTPException(
                status_code=500,
                detail=f"SMTP failed: {type(e).__name__}: {e}",
            )

    return otp


def verify_otp(email: str, purpose: str, otp: str) -> None:
    key = (email.lower(), purpose)
    record = otp_storage.get(key)

    if not record:
        raise HTTPException(status_code=400, detail="No OTP requested or OTP already used")

    if datetime.now(timezone.utc) > record["expires_at"]:
        otp_storage.pop(key, None)
        raise HTTPException(status_code=400, detail="OTP has expired")

    if record["attempts"] >= MAX_OTP_ATTEMPTS:
        otp_storage.pop(key, None)
        raise HTTPException(status_code=400, detail="Too many invalid OTP attempts")

    if hash_otp(otp) != record["otp_hash"]:
        record["attempts"] += 1
        raise HTTPException(status_code=400, detail="Invalid OTP")

    otp_storage.pop(key, None)


# ---------------------------------------------------------
# Routes
# ---------------------------------------------------------
@app.get("/")
def health_check() -> dict[str, Any]:
    return {"status": "ok", "dev_mode": DEV_MODE}


@app.post("/api/signup/request-otp")
def request_signup_otp(payload: SignupRequest) -> dict[str, Any]:
    email = payload.email.lower()
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT 1 FROM users WHERE email = %s", (email,))
            if cur.fetchone():
                raise HTTPException(status_code=409, detail="Email is already registered")
    finally:
        conn.close()

    pending_signups[email] = {
        "name": payload.name.strip(),
        "email": email,
        "phone_no": payload.phone_no.strip(),
        "password_hash": hash_password(payload.password),
    }

    otp = store_and_send_otp(email, "REGISTRATION")

    response: dict[str, Any] = {"message": "Registration OTP sent to your email address"}
    if DEV_MODE:
        response["dev_otp"] = otp
    return response


@app.post("/api/signup/verify-otp", status_code=201)
def verify_signup_otp(payload: VerifySignupOTPRequest) -> dict[str, Any]:
    email = payload.email.lower()
    verify_otp(email, "REGISTRATION", payload.otp)

    signup_data = pending_signups.pop(email, None)
    if not signup_data:
        raise HTTPException(
            status_code=400,
            detail="Signup session expired. Please request a new OTP.",
        )

    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                """
                INSERT INTO users (role_id, name, email, phone_no, password)
                VALUES (%s, %s, %s, %s, %s)
                RETURNING user_id, role_id, name, email, phone_no
                """,
                (
                    DEFAULT_ROLE_ID,
                    signup_data["name"],
                    signup_data["email"],
                    signup_data["phone_no"],
                    signup_data["password_hash"],
                ),
            )
            user: Any = cur.fetchone()
            conn.commit()
    except Exception as e:
        conn.rollback()
        print(f"DB ERROR: {repr(e)}", file=sys.stderr, flush=True)
        raise HTTPException(
            status_code=500,
            detail=f"DB error: {type(e).__name__}: {e}",
        )
    finally:
        conn.close()

    return {
        "message": "Email verified and account created successfully",
        "user": {
            "user_id": user["user_id"],
            "role_id": user["role_id"],
            "name": user["name"],
            "email": user["email"],
            "phone_no": user["phone_no"],
            "account_status": "ACTIVE",
        },
    }


@app.post("/api/login")
def login(payload: LoginRequest) -> dict[str, Any]:
    email = payload.email.lower()
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                """
                SELECT user_id, role_id, name, email, phone_no, password
                FROM users
                WHERE email = %s
                """,
                (email,),
            )
            user: Any = cur.fetchone()
    finally:
        conn.close()

    if not user or not verify_password(payload.password, user["password"]):
        raise HTTPException(status_code=401, detail="Invalid email or password")

    return {
        "message": "Login successful",
        "user": {
            "user_id": user["user_id"],
            "role_id": user["role_id"],
            "name": user["name"],
            "email": user["email"],
            "phone_no": user["phone_no"],
            "account_status": "ACTIVE",
        },
    }


@app.post("/api/forgot-password/request-otp")
def request_forgot_password_otp(payload: ForgotPasswordRequest) -> dict[str, Any]:
    email = payload.email.lower()
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT 1 FROM users WHERE email = %s", (email,))
            if not cur.fetchone():
                raise HTTPException(status_code=404, detail="No account found with this email")
    finally:
        conn.close()

    otp = store_and_send_otp(email, "PASSWORD_RESET")

    response: dict[str, Any] = {"message": "Password reset OTP sent to your email"}
    if DEV_MODE:
        response["dev_otp"] = otp
    return response


@app.post("/api/forgot-password/reset")
def reset_password(payload: ResetPasswordRequest) -> dict[str, Any]:
    email = payload.email.lower()
    verify_otp(email, "PASSWORD_RESET", payload.otp)

    new_hash = hash_password(payload.new_password)
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                "UPDATE users SET password = %s WHERE email = %s RETURNING email",
                (new_hash, email),
            )
            updated: Any = cur.fetchone()
            if not updated:
                raise HTTPException(status_code=404, detail="No account found with this email")
            conn.commit()
    except HTTPException:
        conn.rollback()
        raise
    except Exception as e:
        conn.rollback()
        print(f"DB ERROR: {repr(e)}", file=sys.stderr, flush=True)
        raise HTTPException(
            status_code=500,
            detail=f"DB error: {type(e).__name__}: {e}",
        )
    finally:
        conn.close()

    return {"message": "Password reset successfully"}