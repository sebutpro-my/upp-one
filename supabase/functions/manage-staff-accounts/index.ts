import json, urllib.request, urllib.error, getpass, base64, uuid
BASE = "https://cygghggbaeeasvdwpplf.supabase.co"
ENDPOINT = BASE + "/functions/v1/manage-staff-accounts"
RID = "45e0cc28-1306-4077-9703-ab36d20c396e"
def post(url, body, headers):
    req = urllib.request.Request(url, data=json.dumps(body).encode(), headers=headers, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=180) as r:
            return r.status, json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        try: return e.code, json.loads(e.read())
        except Exception: return e.code, {}
def main():
    key = getpass.getpass("Publishable / anon key: ").strip()
    if not key.startswith("sb_publishable_"):
        try:
            p = key.split(".")[1]
            assert json.loads(base64.urlsafe_b64decode(p + "=" * (-len(p) % 4))).get("role") == "anon"
        except Exception:
            print("STOP: Use publishable or anon key only."); return
    email = input("Administrator email: ").strip()
    password = getpass.getpass("Administrator password: ")
    st, data = post(BASE + "/auth/v1/token?grant_type=password", {"email":email,"password":password}, {"apikey":key,"Content-Type":"application/json"})
    del password
    if st != 200 or not data.get("access_token"):
        print("LOGIN FAILED", st); return
    headers = {"apikey":key,"Authorization":"Bearer " + data["access_token"],"Content-Type":"application/json"}
    del data
    try:
        st, d = post(ENDPOINT, {"operation":"check_access"}, headers)
        if not (st == 200 and d.get("code") == "AUTHORIZED" and d.get("version") == "1.5B-ONBOARDING-PILOT-R2" and d.get("account_mutations_enabled") is False and d.get("pilot_enabled") is True and d.get("pilot_request_id") == RID):
            print("STOP: Pilot configuration not confirmed."); return
        print("PILOT SAFETY GATE: PASS")
        st, d = post(ENDPOINT,{"operation":"registration_status","request_id":str(uuid.uuid4())},headers)
        if st != 403 or d.get("code") != "REGISTRATION_DISABLED":
            print("STOP: Outside pilot request not blocked."); return
        print("OUTSIDE PILOT REQUEST: BLOCKED")
        target = input("Pilot email (same as UPP_ONE_PILOT_EMAIL): ").strip().lower()
        if target == email.lower():
            print("STOP: Use a different email from administrator."); return
        body = {"operation":"validate_registration","request_id":RID,"login_email":target,"role_code":"technical_officer","profile":{"full_name":"UPP ONE Test Staff","display_name":"Test Staff","position_code":"pj"}}
        st,d = post(ENDPOINT,body,headers)
        if st != 200 or d.get("code") != "REGISTRATION_DATA_VALID":
            print("STOP: Validation failed",st,d.get("code")); return
        print("REGISTRATION DATA: VALID")
        wrong = dict(body, operation="register_staff", login_email="outside-pilot@example.invalid")
        if target == wrong["login_email"]:
            print("STOP: Choose a different pilot email."); return
        st,d = post(ENDPOINT,wrong,headers)
        if st != 403 or d.get("code") != "PILOT_SCOPE_DENIED":
            print("STOP: Pilot email restriction not confirmed", st, d.get("code")); return
        print("OUTSIDE PILOT EMAIL: BLOCKED")
        if input("Send one real invitation to this email? Type YES: ") != "YES":
            print("Cancelled."); return
        body["operation"]="register_staff"
        try:
            st,d=post(ENDPOINT,body,headers)
            print("REGISTRATION:",st,d.get("code","UNKNOWN"))
        except Exception as e:
            d = {}
            print("REGISTRATION OUTCOME UNKNOWN:",type(e).__name__)
        st2,d2=post(ENDPOINT,{"operation":"registration_status","request_id":RID},headers)
        print("LEDGER:",st2,d2.get("status",d2.get("code","UNKNOWN")))
        print("REQUEST ID:",RID)
        if d.get("code") != "REGISTRATION_COMPLETED" or d2.get("status") != "completed":
            print("STOP: Do not retry or delete account. Report result.")
        else: print("PILOT REGISTRATION: COMPLETED. Check invitation inbox.")
    finally:
        try:
            req=urllib.request.Request(BASE+"/auth/v1/logout?scope=local",data=b"",headers=headers,method="POST")
            with urllib.request.urlopen(req,timeout=15): print("Temporary test session: CLOSED")
        except Exception: print("Temporary session logout not confirmed.")
try: main()
except Exception as e: print("STOP: Unexpected or network error ("+type(e).__name__+"). Do not retry registration before checking ledger.")
