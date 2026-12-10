import os
import secrets
import sqlite3
import time
from functools import wraps
from pathlib import Path

from flask import Flask, g, jsonify, request, send_from_directory
from werkzeug.security import check_password_hash, generate_password_hash
from werkzeug.utils import secure_filename

app = Flask(__name__)

DB_PATH = os.environ.get("DB_PATH", "telecam.db")
UPLOAD_DIR = Path(os.environ.get("UPLOAD_DIR", "uploads"))
UPLOAD_DIR.mkdir(parents=True, exist_ok=True)


def get_db():
    if "db" not in g:
        conn = sqlite3.connect(DB_PATH, check_same_thread=False)
        conn.row_factory = sqlite3.Row
        g.db = conn
    return g.db


@app.teardown_appcontext
def close_db(exception=None):
    db = g.pop("db", None)
    if db is not None:
        db.close()


def init_db():
    conn = sqlite3.connect(DB_PATH)
    conn.executescript(
        """
        CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            phone TEXT UNIQUE NOT NULL,
            username TEXT UNIQUE NOT NULL,
            display_name TEXT NOT NULL,
            password_hash TEXT NOT NULL,
            token TEXT UNIQUE NOT NULL,
            created_at INTEGER NOT NULL
        );

        CREATE TABLE IF NOT EXISTS chats (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            is_group INTEGER NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL
        );

        CREATE TABLE IF NOT EXISTS chat_members (
            chat_id INTEGER NOT NULL,
            user_id INTEGER NOT NULL,
            PRIMARY KEY (chat_id, user_id)
        );

        CREATE TABLE IF NOT EXISTS messages (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            chat_id INTEGER NOT NULL,
            sender_id INTEGER NOT NULL,
            text TEXT NOT NULL DEFAULT '',
            media_type TEXT NOT NULL DEFAULT 'none',
            media_url TEXT,
            created_at INTEGER NOT NULL
        );
        """
    )
    conn.commit()
    conn.close()


init_db()


def require_auth(fn):
    @wraps(fn)
    def wrapper(*args, **kwargs):
        auth_header = request.headers.get("Authorization", "")
        if not auth_header.startswith("Bearer "):
            return jsonify({"ok": False, "error": "សូមចូលគណនីជាមុនសិន"}), 401
        token = auth_header.split(" ", 1)[1].strip()
        db = get_db()
        user = db.execute("SELECT * FROM users WHERE token = ?", (token,)).fetchone()
        if not user:
            return jsonify({"ok": False, "error": "Session ផុតកំណត់ សូម Login ម្តងទៀត"}), 401
        g.current_user = user
        return fn(*args, **kwargs)

    return wrapper


def serialize_user(row):
    return {
        "id": row["id"],
        "phone": row["phone"],
        "username": row["username"],
        "display_name": row["display_name"],
    }


@app.route("/", methods=["GET"])
def health():
    return jsonify({"ok": True, "service": "TeleCam KH Independent Server", "version": "1.1.0"})


@app.route("/api/auth/register", methods=["POST"])
def register():
    data = request.get_json(silent=True) or {}
    phone = (data.get("phone") or "").strip()
    username = (data.get("username") or "").strip().lstrip("@").lower()
    display_name = (data.get("display_name") or "").strip()
    password = data.get("password") or ""

    if not phone or not username or not display_name or len(password) < 4:
        return jsonify({"ok": False, "error": "សូមបំពេញលេខទូរស័ព្ទ Username ឈ្មោះ និងពាក្យសម្ងាត់ (យ៉ាងតិច ៤ តួ)"}), 400

    db = get_db()
    existing = db.execute("SELECT id FROM users WHERE phone = ? OR username = ?", (phone, username)).fetchone()
    if existing:
        return jsonify({"ok": False, "error": "លេខទូរស័ព្ទ ឬ Username នេះមានរួចហើយ"}), 409

    token = secrets.token_hex(32)
    now = int(time.time())
    cur = db.execute(
        "INSERT INTO users (phone, username, display_name, password_hash, token, created_at) VALUES (?, ?, ?, ?, ?, ?)",
        (phone, username, display_name, generate_password_hash(password), token, now),
    )
    user_id = cur.lastrowid

    chat_cur = db.execute("INSERT INTO chats (title, is_group, created_at) VALUES (?, 0, ?)", ("សាររក្សាទុក (Saved)", now))
    saved_chat_id = chat_cur.lastrowid
    db.execute("INSERT INTO chat_members (chat_id, user_id) VALUES (?, ?)", (saved_chat_id, user_id))
    db.execute(
        "INSERT INTO messages (chat_id, sender_id, text, media_type, created_at) VALUES (?, ?, ?, 'none', ?)",
        (saved_chat_id, user_id, "សូមស្វាគមន៍មកកាន់ TeleCam KH! អ្នកអាចរក្សាទុករូបភាព វីដេអូ សារសំឡេង និងស្វែងរកមិត្តភក្តិតាម @username នៅទីនេះ។", now),
    )
    db.commit()

    user = db.execute("SELECT * FROM users WHERE id = ?", (user_id,)).fetchone()
    return jsonify({"ok": True, "token": token, "user": serialize_user(user)})


@app.route("/api/auth/login", methods=["POST"])
def login():
    data = request.get_json(silent=True) or {}
    identifier = (data.get("identifier") or "").strip().lstrip("@").lower()
    password = data.get("password") or ""

    db = get_db()
    user = db.execute(
        "SELECT * FROM users WHERE LOWER(phone) = ? OR LOWER(username) = ?",
        (identifier, identifier),
    ).fetchone()

    if not user or not check_password_hash(user["password_hash"], password):
        return jsonify({"ok": False, "error": "លេខទូរស័ព្ទ/Username ឬពាក្យសម្ងាត់មិនត្រឹមត្រូវ"}), 401

    return jsonify({"ok": True, "token": user["token"], "user": serialize_user(user)})


@app.route("/api/me", methods=["GET"])
@require_auth
def get_me():
    return jsonify({"ok": True, "user": serialize_user(g.current_user)})


@app.route("/api/users/search", methods=["GET"])
@require_auth
def search_users():
    q = (request.args.get("q") or "").strip().lstrip("@").lower()
    if not q:
        return jsonify({"ok": True, "users": []})

    db = get_db()
    rows = db.execute(
        """
        SELECT id, phone, username, display_name FROM users
        WHERE id != ? AND (LOWER(username) LIKE ? OR LOWER(phone) LIKE ? OR LOWER(display_name) LIKE ?)
        LIMIT 25
        """,
        (g.current_user["id"], f"%{q}%", f"%{q}%", f"%{q}%"),
    ).fetchall()
    return jsonify({"ok": True, "users": [serialize_user(r) for r in rows]})


@app.route("/api/chats", methods=["GET"])
@require_auth
def list_chats():
    db = get_db()
    uid = g.current_user["id"]
    rows = db.execute(
        """
        SELECT c.id, c.title, c.is_group, c.created_at
        FROM chats c
        JOIN chat_members cm ON cm.chat_id = c.id
        WHERE cm.user_id = ?
        """,
        (uid,),
    ).fetchall()

    result = []
    for c in rows:
        cid = c["id"]
        display_title = c["title"]
        if not c["is_group"]:
            other = db.execute(
                """
                SELECT u.display_name, u.username FROM users u
                JOIN chat_members cm ON cm.user_id = u.id
                WHERE cm.chat_id = ? AND u.id != ?
                LIMIT 1
                """,
                (cid, uid),
            ).fetchone()
            if other:
                display_title = f"{other['display_name']} (@{other['username']})"

        last_msg = db.execute(
            "SELECT text, media_type, created_at FROM messages WHERE chat_id = ? ORDER BY id DESC LIMIT 1",
            (cid,),
        ).fetchone()

        last_text = ""
        last_ts = c["created_at"]
        if last_msg:
            last_ts = last_msg["created_at"]
            if last_msg["text"]:
                last_text = last_msg["text"]
            elif last_msg["media_type"] == "photo":
                last_text = "📷 រូបភាព"
            elif last_msg["media_type"] == "video":
                last_text = "🎥 វីដេអូ"
            elif last_msg["media_type"] == "audio":
                last_text = "🎤 សារសំឡេង"

        result.append(
            {
                "id": cid,
                "title": display_title,
                "is_group": bool(c["is_group"]),
                "last_message": last_text,
                "last_timestamp": last_ts,
            }
        )

    result.sort(key=lambda x: x["last_timestamp"], reverse=True)
    return jsonify({"ok": True, "chats": result})


@app.route("/api/chats/direct", methods=["POST"])
@require_auth
def create_direct_chat():
    data = request.get_json(silent=True) or {}
    target_id = data.get("target_user_id")
    if not target_id:
        return jsonify({"ok": False, "error": "Missing target_user_id"}), 400

    db = get_db()
    uid = g.current_user["id"]
    target = db.execute("SELECT * FROM users WHERE id = ?", (target_id,)).fetchone()
    if not target:
        return jsonify({"ok": False, "error": "រកមិនឃើញអ្នកប្រើប្រាស់នេះទេ"}), 404

    existing = db.execute(
        """
        SELECT c.id FROM chats c
        JOIN chat_members m1 ON m1.chat_id = c.id AND m1.user_id = ?
        JOIN chat_members m2 ON m2.chat_id = c.id AND m2.user_id = ?
        WHERE c.is_group = 0
        LIMIT 1
        """,
        (uid, target_id),
    ).fetchone()

    if existing:
        chat_id = existing["id"]
    else:
        now = int(time.time())
        cur = db.execute("INSERT INTO chats (title, is_group, created_at) VALUES (?, 0, ?)", (target["display_name"], now))
        chat_id = cur.lastrowid
        db.execute("INSERT INTO chat_members (chat_id, user_id) VALUES (?, ?)", (chat_id, uid))
        if int(target_id) != uid:
            db.execute("INSERT INTO chat_members (chat_id, user_id) VALUES (?, ?)", (chat_id, target_id))
        db.commit()

    return jsonify(
        {
            "ok": True,
            "chat": {
                "id": chat_id,
                "title": f"{target['display_name']} (@{target['username']})",
                "is_group": False,
                "last_message": "",
                "last_timestamp": int(time.time()),
            },
        }
    )


@app.route("/api/chats/group", methods=["POST"])
@require_auth
def create_group_chat():
    data = request.get_json(silent=True) or {}
    title = (data.get("title") or "").strip()
    member_ids = data.get("member_ids") or []
    if not title:
        return jsonify({"ok": False, "error": "សូមបញ្ចូលឈ្មោះក្រុម"}), 400

    db = get_db()
    now = int(time.time())
    cur = db.execute("INSERT INTO chats (title, is_group, created_at) VALUES (?, 1, ?)", (title, now))
    chat_id = cur.lastrowid

    members = set([g.current_user["id"]] + [int(m) for m in member_ids])
    for m in members:
        db.execute("INSERT OR IGNORE INTO chat_members (chat_id, user_id) VALUES (?, ?)", (chat_id, m))
    db.commit()

    return jsonify(
        {
            "ok": True,
            "chat": {
                "id": chat_id,
                "title": title,
                "is_group": True,
                "last_message": "",
                "last_timestamp": now,
            },
        }
    )


@app.route("/api/chats/<int:chat_id>/messages", methods=["GET"])
@require_auth
def get_messages(chat_id):
    db = get_db()
    uid = g.current_user["id"]
    member = db.execute("SELECT 1 FROM chat_members WHERE chat_id = ? AND user_id = ?", (chat_id, uid)).fetchone()
    if not member:
        return jsonify({"ok": False, "error": "គ្មានសិទ្ធិចូលមើល Chat នេះទេ"}), 403

    rows = db.execute(
        """
        SELECT m.id, m.chat_id, m.sender_id, u.display_name AS sender_name,
               m.text, m.media_type, m.media_url, m.created_at
        FROM messages m
        JOIN users u ON u.id = m.sender_id
        WHERE m.chat_id = ?
        ORDER BY m.id ASC
        LIMIT 100
        """,
        (chat_id,),
    ).fetchall()

    msgs = [
        {
            "id": r["id"],
            "chat_id": r["chat_id"],
            "sender_id": r["sender_id"],
            "sender_name": r["sender_name"],
            "is_outgoing": r["sender_id"] == uid,
            "text": r["text"],
            "media_type": r["media_type"],
            "media_url": r["media_url"],
            "timestamp": r["created_at"],
        }
        for r in rows
    ]
    return jsonify({"ok": True, "messages": msgs})


@app.route("/api/chats/<int:chat_id>/messages", methods=["POST"])
@require_auth
def send_message(chat_id):
    db = get_db()
    uid = g.current_user["id"]
    member = db.execute("SELECT 1 FROM chat_members WHERE chat_id = ? AND user_id = ?", (chat_id, uid)).fetchone()
    if not member:
        return jsonify({"ok": False, "error": "គ្មានសិទ្ធិផ្ញើសារទៅ Chat នេះទេ"}), 403

    data = request.get_json(silent=True) or {}
    text = (data.get("text") or "").strip()
    media_type = data.get("media_type") or "none"
    media_url = data.get("media_url")

    if not text and not media_url:
        return jsonify({"ok": False, "error": "សារទទេ"}), 400

    now = int(time.time())
    cur = db.execute(
        "INSERT INTO messages (chat_id, sender_id, text, media_type, media_url, created_at) VALUES (?, ?, ?, ?, ?, ?)",
        (chat_id, uid, text, media_type, media_url, now),
    )
    db.commit()

    return jsonify(
        {
            "ok": True,
            "message": {
                "id": cur.lastrowid,
                "chat_id": chat_id,
                "sender_id": uid,
                "sender_name": g.current_user["display_name"],
                "is_outgoing": True,
                "text": text,
                "media_type": media_type,
                "media_url": media_url,
                "timestamp": now,
            },
        }
    )


@app.route("/api/upload", methods=["POST"])
@require_auth
def upload_media():
    if "file" not in request.files:
        return jsonify({"ok": False, "error": "No file uploaded"}), 400
    f = request.files["file"]
    if not f.filename:
        return jsonify({"ok": False, "error": "Empty filename"}), 400

    ext = Path(secure_filename(f.filename)).suffix.lower() or ".bin"
    filename = f"{int(time.time())}_{secrets.token_hex(6)}{ext}"
    dest = UPLOAD_DIR / filename
    f.save(dest)

    if ext in (".mp4", ".mov", ".m4v"):
        media_type = "video"
    elif ext in (".m4a", ".aac", ".wav", ".mp3"):
        media_type = "audio"
    else:
        media_type = "photo"
    return jsonify({"ok": True, "url": f"/uploads/{filename}", "media_type": media_type})


@app.route("/uploads/<path:filename>", methods=["GET"])
def serve_upload(filename):
    return send_from_directory(UPLOAD_DIR, filename)


if __name__ == "__main__":
    port = int(os.environ.get("PORT", 10000))
    app.run(host="0.0.0.0", port=port)
