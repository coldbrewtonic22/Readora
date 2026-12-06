"""Validate v2 permission boundaries with actual Auth and Firestore rules."""

import json
import uuid
from datetime import datetime, timedelta, timezone
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from test_readora_emulators import FIRESTORE, ROOT, account, api, seed


def field(value):
    if value is None:
        return {"nullValue": None}
    if isinstance(value, bool):
        return {"booleanValue": value}
    if isinstance(value, int):
        return {"integerValue": str(value)}
    if isinstance(value, datetime):
        return {"timestampValue": value.isoformat().replace("+00:00", "Z")}
    if isinstance(value, dict):
        return {"mapValue": {"fields": fields(value)}}
    if isinstance(value, list):
        return {"arrayValue": {"values": [field(item) for item in value]}}
    return {"stringValue": value}


def fields(data):
    return {key: field(value) for key, value in data.items()}


def get(path, token):
    request = Request(f"{FIRESTORE}/{path}", headers={"Authorization": f"Bearer {token}"})
    try:
        with urlopen(request, timeout=10) as reply:
            return reply.status
    except HTTPError as error:
        return error.code


def update(path, values, server_time=(), mask=None):
    transaction = {"update": {"name": f"{ROOT}/{path}", "fields": fields(values)}}
    if server_time:
        transaction["updateTransforms"] = [
            {"fieldPath": item, "setToServerValue": "REQUEST_TIME"} for item in server_time
        ]
    if mask is not None:
        transaction["updateMask"] = {"fieldPaths": mask}
    return transaction


def commit(token, *writes):
    return api(f"{FIRESTORE}:commit", token, {"writes": writes})


def delete(path):
    return {"delete": f"{ROOT}/{path}"}


def eq(key, value):
    return {"fieldFilter": {"field": {"fieldPath": key}, "op": "EQUAL", "value": field(value)}}


def query(parent, collection, token, predicates):
    body = {"from": [{"collectionId": collection}], "limit": 20}
    if len(predicates) == 1:
        body["where"] = predicates[0]
    elif predicates:
        body["where"] = {"compositeFilter": {"op": "AND", "filters": predicates}}
    url = FIRESTORE + (f"/{parent}" if parent else "") + ":runQuery"
    return api(url, token, {"structuredQuery": body})


def profile_matches(token, column, prefix):
    body = {"structuredQuery": {
        "from": [{"collectionId": "communityProfiles"}],
        "orderBy": [{"field": {"fieldPath": column}, "direction": "ASCENDING"}],
        "startAt": {"values": [field(prefix)], "before": True},
        "endAt": {"values": [field(prefix + "\U0010ffff")], "before": False},
        "limit": 20,
    }}
    request = Request(f"{FIRESTORE}:runQuery", data=json.dumps(body).encode(),
                      headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json"})
    with urlopen(request, timeout=12) as reply:
        return [row["document"]["name"].rsplit("/", 1)[-1] for row in json.load(reply)
                if "document" in row]


def fixture(name, role="user"):
    uid, token = account(f"{name}-{uuid.uuid4().hex[:8]}@example.test", role)
    seed(f"users/{uid}", fields({"role": role, "status": "active", "displayName": name}))
    return uid, token


def social():
    a, author = fixture("author")
    b, follower = fixture("follower")
    c, outsider = fixture("outsider", "admin")
    for uid, token, name in ((a, author, "author"), (b, follower, "follower")):
        profile = update(f"communityProfiles/{uid}", {
            "handle": name, "name": name, "nameNorm": name, "bio": "", "bioNorm": "",
        })
        assert commit(token, profile) == 200
    assert commit(author, update(f"communityProfiles/{a}", {
        "handle": "loctt", "name": "Tiến Lộc", "nameNorm": "tien loc",
        "bio": "", "bioNorm": "",
    })) == 200
    assert profile_matches(follower, "handle", "loctt") == [a]
    assert profile_matches(follower, "nameNorm", "tien loc") == [a]
    assert profile_matches(follower, "nameNorm", "khong co") == []
    book = "communityPosts/" + uuid.uuid4().hex[:20]
    assert commit(author, update(book, {
        "authorId": a, "authorName": "Tiến Lộc", "visibility": "public", "kind": "book",
        "text": "", "textNorm": "", "title": "Thiết bị nhúng", "titleNorm": "thiet bi nhung",
        "authors": ["Tác giả"], "book": {"key": "shared_ebook", "isbn": None,
                                           "format": "ebook", "cover": None},
    }, ("createdAt",))) == 200
    assert get(book, follower) == 200
    post = "communityPosts/" + uuid.uuid4().hex[:20]
    assert commit(author, update(post, {
        "authorId": a, "authorName": "Tiến Lộc", "visibility": "followers", "kind": "quote",
        "text": "Đêm trắng", "title": "Đêm trắng", "titleNorm": "dem trang",
        "textNorm": "dem trang", "authors": [], "book": None,
    }, ("createdAt",))) == 200
    restricted = [eq("authorId", a), eq("visibility", "followers")]
    assert query("", "communityPosts", outsider, restricted) == 403
    assert get(post, outsider) == 403
    assert get(post, follower) == 403
    follow = f"communityProfiles/{a}/followers/{b}"
    assert commit(outsider, update(follow, {}, ("createdAt",))) == 403
    assert commit(follower, update(follow, {}, ("createdAt",))) == 200
    assert query("", "communityPosts", follower, restricted) == 200
    comment = post + "/comments/c1"
    assert commit(follower, update(comment, {
        "authorId": b, "authorName": "follower", "text": "Hay", "textNorm": "hay",
    }, ("createdAt",))) == 200
    assert get(comment, outsider) == 403
    assert query(post, "comments", outsider, []) == 403
    assert query(post, "comments", follower, []) == 200
    assert commit(follower, delete(follow)) == 200
    assert get(post, follower) == 403
    assert get(comment, follower) == 403
    assert commit(author, update(post, {"visibility": "public"}, mask=["visibility"])) == 200
    assert query("", "communityPosts", outsider, [eq("visibility", "public")]) == 200
    assert get(comment, outsider) == 200
    assert commit(author, delete(post)) == 200
    assert get(post, outsider) == 404
    assert get(comment, outsider) == 403
    assert get(f"users/{a}/books/private", follower) == 403
    print("SOCIAL-01/02: profile search, ebook with empty caption, follow, queries, comments, revocation")


def family():
    parent, ptoken = fixture("parent")
    child, ctoken = fixture("child")
    _, outsider = fixture("outsider")
    invite = uuid.uuid4().hex[:20]
    expired = uuid.uuid4().hex[:20]
    extra = uuid.uuid4().hex[:20]
    live_path = f"familyInvites/{invite}"
    expired_path = f"familyInvites/{expired}"
    link = f"familyLinks/{child}"
    invitation = {
        "parentId": parent, "childId": child, "parentName": "parent",
        "expiresAt": datetime.now(timezone.utc) + timedelta(hours=1), "claimedAt": None,
    }
    assert commit(ptoken, update(live_path, invitation)) == 200
    assert commit(ptoken, update(f"familyInvites/{extra}", invitation)) == 200
    assert commit(ptoken, update(f"familyInvites/{uuid.uuid4().hex[:20]}",
                                {**invitation, "childId": parent})) == 403
    assert get(f"familyInvites/{uuid.uuid4().hex[:20]}", ctoken) == 404
    assert get(link, ctoken) == 404
    assert get(f"familyLinks/{parent}", ptoken) == 404
    seed(expired_path, fields({**invitation, "expiresAt": datetime.now(timezone.utc) - timedelta(minutes=1)}))
    assert get(live_path, outsider) == 403
    assert get(live_path, ctoken) == 200
    assert commit(ctoken, update(live_path, {}, ("claimedAt",), [])) == 403
    def accept(path, code):
        return commit(ctoken,
                      update(path, {}, ("claimedAt",), []),
                      update(link, {"parentId": parent, "parentName": "parent",
                                    "childName": "child", "inviteId": code}, ("createdAt",)))
    assert accept(expired_path, expired) == 403
    assert accept(live_path, invite) == 200
    assert get(link, ctoken) == 200
    assert get(link, ptoken) == 200
    assert accept(f"familyInvites/{extra}", extra) == 403
    assert commit(ctoken, delete(f"users/{child}")) == 403
    assert commit(ptoken, delete(f"users/{child}")) == 403
    assert query("", "familyLinks", ptoken, [eq("parentId", parent)]) == 200
    assert get(link, outsider) == 403

    device = "rd-" + uuid.uuid4().hex[:12]
    corner = f"familyCorners/{child}"
    claimed = datetime.now(timezone.utc)
    seed(f"devices/{device}", fields({"ownerUid": child, "claimedAt": claimed}))
    assert commit(ctoken, update(corner, {
        "deviceId": device, "assignmentId": uuid.uuid4().hex[:20],
        "timeZone": "Asia/Ho_Chi_Minh", "claimedAt": claimed,
    })) == 200
    assert get(corner, ptoken) == 200
    assert get(corner, outsider) == 403
    assert get(f"devices/{device}", ptoken) == 403
    assert get(f"users/{child}/books/private", ptoken) == 403

    collection = f"familyReminders/{child}/items"
    assigned = f"{collection}/assigned"
    personal = f"{collection}/personal"
    reminder = {
        "authorId": parent, "linkId": invite, "hour": 9, "minute": 0, "days": 31,
        "text": "Học bài", "textNorm": "hoc bai", "version": 1, "ackVersion": 0, "exact": None,
    }
    assert commit(ptoken, update(assigned, reminder, ("updatedAt",))) == 200
    assert query(f"familyReminders/{child}", "items", ctoken, [eq("authorId", parent), eq("linkId", invite)]) == 200
    assert commit(ctoken, update(assigned, {"text": "Đổi lịch"}, mask=["text"])) == 403
    assert commit(ctoken, delete(assigned)) == 403
    assert commit(ctoken, update(assigned, {"ackVersion": 1, "exact": False}, mask=["ackVersion", "exact"])) == 200
    assert commit(ctoken, update(assigned, {"ackVersion": 0, "exact": None}, mask=["ackVersion", "exact"])) == 200
    assert commit(ctoken, update(personal, {**reminder, "authorId": child, "linkId": None}, ("updatedAt",))) == 200
    assert get(personal, ptoken) == 403
    assert commit(ptoken, delete(assigned)) == 200
    assert commit(ptoken, update(assigned, reminder, ("updatedAt",))) == 200
    assert commit(ptoken, delete(link)) == 200
    assert get(corner, ptoken) == 403
    assert get(assigned, ctoken) == 403
    assert get(assigned, ptoken) == 403
    assert accept(live_path, invite) == 403
    assert accept(f"familyInvites/{extra}", extra) == 200
    print("FAMILY-01/04: one-time invite, expiry, outsider and private data denied, reminder roles")


def ebook():
    uid, token = fixture("reader")
    now = datetime.now(timezone.utc)
    base = f"users/{uid}"
    book = {"format": "ebook", "title": "Dem trang", "status": "reading",
            "startedAt": now, "pageCount": 3}
    seed(f"{base}/books/ebook", fields(book))
    seed(f"{base}/books/audio", fields({**book, "format": "audio"}))
    lock = f"{base}/sessions/_active"
    session = {
        "kind": "listen", "trigger": "player", "status": "active", "bookId": "ebook",
        "bookTitle": "Dem trang", "bookFormat": "ebook", "startedAt": now,
        "lastHeartbeatAt": now, "endedAt": None, "activeSec": 0, "pauses": [],
        "localDate": now.date().isoformat(), "startTrack": 0, "startPositionSec": 0,
    }
    reading = {**session, "kind": "read", "trigger": "manual",
               "startPage": 1, "endPage": None, "pagesRead": 0}
    assert commit(token, update(lock, {"sessionId": "read"}),
                  update(f"{base}/sessions/read", reading)) == 200
    assert commit(token, update(lock, {"sessionId": "ebook"}),
                  update(f"{base}/sessions/ebook", session)) == 403
    assert commit(token, delete(lock), delete(f"{base}/sessions/read")) == 200
    assert commit(token, update(lock, {"sessionId": "ebook"}),
                  update(f"{base}/sessions/ebook", session)) == 200
    audio = {**session, "bookId": "audio", "bookFormat": "audio"}
    assert commit(token, update(lock, {"sessionId": "audio"}),
                  update(f"{base}/sessions/audio", audio)) == 403
    assert commit(token, delete(lock), delete(f"{base}/sessions/ebook")) == 200
    assert commit(token, update(lock, {"sessionId": "audio"}),
                  update(f"{base}/sessions/audio", audio)) == 200
    print("EBOOK-04: ebook read, ebook listen and audiobook share one lock")


if __name__ == "__main__":
    warmup = Request(f"{FIRESTORE}/communityProfiles?pageSize=1",
                     headers={"Authorization": "Bearer owner"})
    with urlopen(warmup, timeout=30) as response:
        response.read()
    social()
    family()
    ebook()
