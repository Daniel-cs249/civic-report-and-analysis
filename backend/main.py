import os
import re
from datetime import datetime, timedelta, timezone
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, EmailStr, field_validator
from passlib.context import CryptContext
from jose import jwt
from psycopg2 import errors
from database import get_connection

app = FastAPI(title="Civic Report & Analysis API")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")
JWT_SECRET = os.getenv("JWT_SECRET", "dev-secret")
ALGORITHM = "HS256"

PASSWORD_REGEX = re.compile(
    r'^(?=.*[A-Z])(?=.*\d)(?=.*[!@#$%^&*(),.?":{}|<>\-_+=]).{6,}$'
)


def validate_password_strength(value: str) -> str:
    if not PASSWORD_REGEX.match(value):
        raise ValueError(
            "Password must be at least 6 characters and include 1 uppercase letter, 1 number, and 1 special symbol."
        )
    return value


class SignupRequest(BaseModel):
    role_id: int
    name: str
    email: EmailStr
    phone_no: str
    password: str

    @field_validator("password")
    @classmethod
    def check_password(cls, v: str) -> str:
        return validate_password_strength(v)


class LoginRequest(BaseModel):
    email: EmailStr
    password: str


class ForgotPasswordRequest(BaseModel):
    email: EmailStr
    new_password: str

    @field_validator("new_password")
    @classmethod
    def check_password(cls, v: str) -> str:
        return validate_password_strength(v)


@app.get("/")
def health_check():
    return {"status": "ok", "service": "Civic Report & Analysis API"}


@app.get("/api/roles")
def get_roles():
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT role_id, role_name FROM roles ORDER BY role_id")
            return cur.fetchall()
    finally:
        conn.close()


@app.post("/api/signup", status_code=201)
def signup(payload: SignupRequest):
    hashed_pw = pwd_context.hash(payload.password)
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                """
                INSERT INTO users (role_id, name, email, phone_no, password)
                VALUES (%s, %s, %s, %s, %s)
                RETURNING user_id, role_id, name, email, phone_no
                """,
                (payload.role_id, payload.name, payload.email, payload.phone_no, hashed_pw),
            )
            new_user = cur.fetchone()
            conn.commit()
            return {"message": "Account created successfully", "user": new_user}
    except errors.UniqueViolation:
        conn.rollback()
        raise HTTPException(status_code=409, detail="Email or phone number already exists")
    except Exception as e:
        conn.rollback()
        raise HTTPException(status_code=500, detail=str(e))
    finally:
        conn.close()


@app.post("/api/login")
def login(creds: LoginRequest):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                """
                SELECT u.user_id, u.name, u.email, u.phone_no, u.password, r.role_name
                FROM users u
                JOIN roles r ON u.role_id = r.role_id
                WHERE u.email = %s
                """,
                (creds.email,),
            )
            user = cur.fetchone()
    finally:
        conn.close()

    if not user or not pwd_context.verify(creds.password, user["password"]):
        raise HTTPException(status_code=401, detail="Invalid email or password")

    expire = datetime.now(timezone.utc) + timedelta(hours=1)
    token = jwt.encode(
        {"user_id": user["user_id"], "role": user["role_name"], "exp": expire},
        JWT_SECRET,
        algorithm=ALGORITHM,
    )

    return {
        "message": "Login successful",
        "token": token,
        "user": {
            "user_id": user["user_id"],
            "name": user["name"],
            "email": user["email"],
            "phone_no": user["phone_no"],
            "role": user["role_name"],
        },
    }


@app.post("/api/forgot-password")
def forgot_password(payload: ForgotPasswordRequest):
    hashed_pw = pwd_context.hash(payload.new_password)
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                "UPDATE users SET password = %s WHERE email = %s RETURNING user_id",
                (hashed_pw, payload.email),
            )
            updated = cur.fetchone()
            if not updated:
                raise HTTPException(status_code=404, detail="No user found with this email")
            conn.commit()
            return {"message": "Password updated successfully"}
    finally:
        conn.close()