
import os
import secrets
import hashlib
import hmac
import smtplib

import re
from datetime import datetime, timedelta, timezone
from email.message import EmailMessage

from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, EmailStr, Field, field_validator
from pydantic import BaseModel, EmailStr, field_validator
from passlib.context import CryptContext
from jose import jwt
from psycopg2 import errors

from database import get_connection

load_dotenv()

# ==========================================
# APPLICATION CONFIGURATION
# ==========================================

app = FastAPI(title="Civic Report & Analysis API")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

pwd_context = CryptContext(
    schemes=["bcrypt"],
    deprecated="auto"
)

JWT_SECRET = os.getenv("JWT_SECRET")
ALGORITHM = "HS256"

SMTP_EMAIL = os.getenv("SMTP_EMAIL")
SMTP_PASSWORD = os.getenv("SMTP_PASSWORD")
SMTP_HOST = os.getenv("SMTP_HOST", "smtp.gmail.com")
SMTP_PORT = int(os.getenv("SMTP_PORT", "587"))

OTP_EXPIRY_SECONDS = 300
MAX_OTP_ATTEMPTS = 5

# Temporary in-memory storage.
# OTPs and pending signup details are NOT stored in PostgreSQL.

otp_storage = {}
pending_signups = {}


# ==========================================
# PASSWORD VALIDATION
# ==========================================

PASSWORD_REGEX = re.compile(
    r'^(?=.*[A-Z])(?=.*\d)(?=.*[!@#$%^&*(),.?":{}|<>\-_+=]).{8,}$'
PASSWORD_REGEX = re.compile(
    r'^(?=.*[A-Z])(?=.*\d)(?=.*[!@#$%^&*(),.?":{}|<>\-_+=]).{6,}$'
)


def validate_password_strength(value: str) -> str:

    if not PASSWORD_REGEX.match(value):
        raise ValueError(
            "Password must be at least 8 characters "
            "and include 1 uppercase letter, 1 number, "
            "and 1 special symbol."
        )

    return value


# ==========================================
# REQUEST MODELS
# ==========================================

    if not PASSWORD_REGEX.match(value):
        raise ValueError(
            "Password must be at least 6 characters and include 1 uppercase letter, 1 number, and 1 special symbol."
        )
    return value


class SignupRequest(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    email: EmailStr
    phone_no: str | None = Field(default=None, max_length=20)
    password: str

    @field_validator("password")
    @classmethod
    def check_password(cls, value: str) -> str:
        return validate_password_strength(value)


class OTPVerificationRequest(BaseModel):
    email: EmailStr
    otp: str = Field(pattern=r"^\d{6}$")
    def check_password(cls, v: str) -> str:
        return validate_password_strength(v)


class LoginRequest(BaseModel):
    email: EmailStr
    password: str


class ForgotPasswordRequest(BaseModel):
    email: EmailStr


class ResetPasswordRequest(BaseModel):
    email: EmailStr
    otp: str = Field(pattern=r"^\d{6}$")
    new_password: str

    @field_validator("new_password")
    @classmethod
    def check_password(cls, value: str) -> str:
        return validate_password_strength(value)


# ==========================================
# EMAIL CONFIGURATION
# ==========================================

def send_otp_email(receiver_email, otp, purpose):

    if not SMTP_EMAIL or not SMTP_PASSWORD:
        raise HTTPException(
            status_code=500,
            detail="SMTP configuration is missing"
        )

    message = EmailMessage()
    message["Subject"] = f"Civic Connect - {purpose} OTP"
    message["From"] = SMTP_EMAIL
    message["To"] = receiver_email

    message.set_content(
        f"""
Hello,

Your OTP for {purpose.lower()} is:

{otp}

This OTP is valid for 5 minutes.

Please do not share this OTP with anyone.

Regards,
Civic Connect Team
"""
    )

    try:
        with smtplib.SMTP(
            SMTP_HOST,
            SMTP_PORT,
            timeout=15
        ) as server:

            server.starttls()
            server.login(SMTP_EMAIL, SMTP_PASSWORD)
            server.send_message(message)

    except Exception:
        raise HTTPException(
            status_code=500,
            detail="Unable to send OTP email. Please try again."
        )


# ==========================================
# OTP FUNCTIONS
# ==========================================

def generate_otp():
    return f"{secrets.randbelow(1000000):06d}"


def hash_otp(otp):
    return hashlib.sha256(otp.encode()).hexdigest()


def store_and_send_otp(email, purpose):

    otp = generate_otp()
    key = (email, purpose)

    otp_storage[key] = {
        "otp_hash": hash_otp(otp),
        "expires_at": (
            datetime.now(timezone.utc)
            + timedelta(seconds=OTP_EXPIRY_SECONDS)
        ),
        "attempts": 0
    }

    try:
        send_otp_email(email, otp, purpose)

    except Exception:
        otp_storage.pop(key, None)
        raise


def verify_stored_otp(email, otp, purpose):

    key = (email, purpose)
    stored = otp_storage.get(key)

    if not stored:
        raise HTTPException(
            status_code=400,
            detail="OTP not found. Please request a new OTP."
        )

    if datetime.now(timezone.utc) > stored["expires_at"]:
        otp_storage.pop(key, None)

        raise HTTPException(
            status_code=400,
            detail="OTP expired. Please request a new OTP."
        )

    if stored["attempts"] >= MAX_OTP_ATTEMPTS:
        otp_storage.pop(key, None)

        raise HTTPException(
            status_code=400,
            detail="Maximum OTP attempts exceeded. Request a new OTP."
        )

    entered_hash = hash_otp(otp)

    if not hmac.compare_digest(
        stored["otp_hash"],
        entered_hash
    ):
        stored["attempts"] += 1

        raise HTTPException(
            status_code=400,
            detail="Invalid OTP"
        )


# ==========================================
# JWT TOKEN FUNCTION
# ==========================================

def create_access_token(user_id, role):

    if not JWT_SECRET:
        raise HTTPException(
            status_code=500,
            detail="JWT_SECRET is not configured"
        )

    expiry = datetime.now(timezone.utc) + timedelta(hours=1)

    return jwt.encode(
        {
            "user_id": user_id,
            "role": role,
            "exp": expiry
        },
        JWT_SECRET,
        algorithm=ALGORITHM
    )


# ==========================================
# HEALTH CHECK
# ==========================================

@app.get("/")
def health_check():






    return {
        "status": "ok",
        "service": "Civic Report & Analysis API"
    }


# ==========================================
# GET AVAILABLE ROLES
# ==========================================


@app.get("/api/roles")
def get_roles():

    conn = get_connection()

    try:
        with conn.cursor() as cur:
            cur.execute(
                """
                SELECT unnest(
                    enum_range(NULL::user_role)
                )::text AS role_name
                """
            )

            return cur.fetchall()

    finally:
        conn.close()

# ==========================================
# SIGNUP - REQUEST OTP
# ==========================================

@app.post("/api/signup/request-otp")
def signup_request_otp(payload: SignupRequest):

    email = str(payload.email).strip().lower()
    name = payload.name.strip()

    if not name:
        raise HTTPException(
            status_code=422,
            detail="Name cannot be empty"
        )

    phone_no = (
        payload.phone_no.strip()
        if payload.phone_no and payload.phone_no.strip()
        else None
    )

    conn = get_connection()

    try:
        with conn.cursor() as cur:

            cur.execute(
                """
                SELECT user_id
                FROM users
                WHERE lower(btrim(email)) = %s
                """,
                (email,)
            )

            if cur.fetchone():
                raise HTTPException(
                    status_code=409,
                    detail="Email is already registered"
                )

            if phone_no:
                cur.execute(
                    """
                    SELECT user_id
                    FROM users
                    WHERE phone_no = %s
                    """,
                    (phone_no,)
                )

                if cur.fetchone():
                    raise HTTPException(
                        status_code=409,
                        detail="Phone number is already registered"
                    )

    finally:
        conn.close()

    pending_signups[email] = {
        "name": name,
        "email": email,
        "phone_no": phone_no,
        "password_hash": pwd_context.hash(payload.password)
    }

    try:
        store_and_send_otp(email, "REGISTRATION")

    except Exception:
        pending_signups.pop(email, None)
        raise

    return {
        "message": "Registration OTP sent to your email address"
    }


# ==========================================
# SIGNUP - VERIFY OTP AND CREATE ACCOUNT
# ==========================================

@app.post("/api/signup/verify-otp", status_code=201)
def signup_verify_otp(payload: OTPVerificationRequest):

    email = str(payload.email).strip().lower()

    if email not in pending_signups:
        raise HTTPException(
            status_code=400,
            detail="Registration request not found. Please register again."
        )

    verify_stored_otp(
        email,
        payload.otp,
        "REGISTRATION"
    )

    signup_data = pending_signups[email]


@app.post("/api/signup", status_code=201)
def signup(payload: SignupRequest):
    hashed_pw = pwd_context.hash(payload.password)
    conn = get_connection()

    try:
        with conn.cursor() as cur:

            cur.execute(
                """
                INSERT INTO users (
                    name,
                    email,
                    email_verified_at,
                    phone_no,
                    password_hash,
                    role,
                    account_status
                )
                VALUES (
                    %s, %s, %s, %s, %s,
                    'CITIZEN'::user_role,
                    'PENDING'
                )
                RETURNING
                    user_id,
                    name,
                    email,
                    email_verified_at,
                    phone_no,
                    role,
                    account_status
                """,
                (
                    signup_data["name"],
                    email,
                    datetime.now(timezone.utc),
                    signup_data["phone_no"],
                    signup_data["password_hash"]
                )
            )

            new_user = cur.fetchone()

        conn.commit()

        otp_storage.pop((email, "REGISTRATION"), None)
        pending_signups.pop(email, None)

        return {
            "message": "Email verified and account created successfully",
            "user": new_user
        }

    except errors.UniqueViolation:
        conn.rollback()

        raise HTTPException(
            status_code=409,
            detail="Email or phone number is already registered"
        )

    except Exception:
        conn.rollback()
        raise

    finally:
        conn.close()

# ==========================================
# LOGIN - CHECK PASSWORD AND SEND OTP
# ==========================================

@app.post("/api/login")
def login(creds: LoginRequest):

    email = str(creds.email).strip().lower()

    conn = get_connection()

    try:
        with conn.cursor() as cur:

            cur.execute(
                """
                SELECT
                    user_id,
                    name,
                    email,
                    phone_no,
                    password_hash,
                    role::text AS role,
                    account_status,
                    email_verified_at
                FROM users
                WHERE lower(btrim(email)) = %s
                """,
                (email,)
            )

            user = cur.fetchone()

    finally:
        conn.close()

    if not user or not pwd_context.verify(
        creds.password,
        user["password_hash"]
    ):
        raise HTTPException(
            status_code=401,
            detail="Invalid email or password"
        )

    if not user["email_verified_at"]:
        raise HTTPException(
            status_code=403,
            detail="Your email address is not verified"
        )

    if user["account_status"] != "ACTIVE":
        raise HTTPException(
            status_code=403,
            detail="Your account is not active. Please contact the administrator."
        )

    store_and_send_otp(email, "LOGIN")

    return {
        "message": "Password verified. Login OTP sent to your email."
    }


# ==========================================
# LOGIN - VERIFY OTP AND RETURN JWT
# ==========================================

@app.post("/api/login/verify-otp")
def login_verify_otp(payload: OTPVerificationRequest):

    email = str(payload.email).strip().lower()

    verify_stored_otp(
        email,
        payload.otp,
        "LOGIN"
    )

    conn = get_connection()

    try:
        with conn.cursor() as cur:

            cur.execute(
                """
                SELECT
                    user_id,
                    name,
                    email,
                    phone_no,
                    role::text AS role,
                    account_status
                FROM users
                WHERE lower(btrim(email)) = %s
                """,
                (email,)
            )

            user = cur.fetchone()

    finally:
        conn.close()

    if not user or user["account_status"] != "ACTIVE":
        raise HTTPException(
            status_code=403,
            detail="Your account is not active"
        )

    otp_storage.pop((email, "LOGIN"), None)

    token = create_access_token(
        user["user_id"],
        user["role"]
    )

    return {
        "message": "Login successful",
        "token": token,
        "user": {
            "user_id": user["user_id"],
            "name": user["name"],
            "email": user["email"],
            "phone_no": user["phone_no"],
            "role": user["role"]
        }
    }

# ==========================================
# FORGOT PASSWORD - REQUEST OTP
# ==========================================

@app.post("/api/forgot-password/request-otp")
def forgot_password_request_otp(
    payload: ForgotPasswordRequest
):

    email = str(payload.email).strip().lower()

    conn = get_connection()

    try:
        with conn.cursor() as cur:

            cur.execute(
                """
                SELECT user_id
                FROM users
                WHERE lower(btrim(email)) = %s
                """,
                (email,)
            )

            user = cur.fetchone()

    finally:
        conn.close()

    if not user:
        raise HTTPException(
            status_code=404,
            detail="No account found with this email"
        )

    store_and_send_otp(email, "PASSWORD_RESET")

    return {
        "message": "Password reset OTP sent to your email"
    }


# ==========================================
# FORGOT PASSWORD - VERIFY OTP AND UPDATE
# ==========================================

@app.post("/api/forgot-password/verify-otp")
def forgot_password_verify_otp(
    payload: ResetPasswordRequest
):

    email = str(payload.email).strip().lower()

    verify_stored_otp(
        email,
        payload.otp,
        "PASSWORD_RESET"
    )

    hashed_password = pwd_context.hash(
        payload.new_password
    )

@app.post("/api/forgot-password")
def forgot_password(payload: ForgotPasswordRequest):
    hashed_pw = pwd_context.hash(payload.new_password)
    conn = get_connection()

    try:
        with conn.cursor() as cur:

            cur.execute(
                """
                UPDATE users
                SET password_hash = %s
                WHERE lower(btrim(email)) = %s
                RETURNING user_id
                """,
                (hashed_password, email)
            )

            updated = cur.fetchone()

            if not updated:
                raise HTTPException(
                    status_code=404,
                    detail="No account found with this email"
                )

        conn.commit()

        otp_storage.pop((email, "PASSWORD_RESET"), None)

        return {
            "message": "Password updated successfully"
        }

    except HTTPException:
        conn.rollback()
        raise

    except Exception:
        conn.rollback()
        raise

    finally:
        conn.close()
