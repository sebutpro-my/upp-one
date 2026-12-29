import { createClient } from "npm:@supabase/supabase-js@2.49.4";

// Controlled Production onboarding: one exact identity or a bounded approved roster.
const VERSION = "1.0-ONBOARDING-PRODUCTION-R3";
const ORIGIN = "https://sebutpro-my.github.io";
const REDIRECT = `${ORIGIN}/upp-one/`;
const PRODUCTION_URL = "https://cygghggbaeeasvdwpplf.supabase.co";

const URL = Deno.env.get("SUPABASE_URL") ?? "";
const ANON = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

// Bound outbound calls, including response-body reads. Never log credentials.
function boundedFetch(timeoutMs: number): typeof fetch {
  return (input, init) => {
    const timeout = AbortSignal.timeout(timeoutMs);
    const existing = init?.signal ?? (input instanceof Request ? input.signal : null);
    const signal = existing ? AbortSignal.any([existing, timeout]) : timeout;
    return fetch(input, { ...init, signal });
  };
}

const ROLES = [
  "management", "technical_officer",
  "administration", "finance",
  "operational_support", "viewer",
];

const POSITIONS = ["ppp", "jurutera", "pj", "ptk", "pt", "ps", "pk"];

type ApprovedScope = {
  email: string;
  fullName: string;
  position: string;
  role: string;
  requestId?: string;
};

// Legacy single identity remains supported. Batch entries use fixed UUIDs and
// position-derived roles; one invalid/duplicate entry disables the whole scope.
const BATCH_ROLES: Record<string, string> = {
  ppp: "management", pj: "technical_officer", pt: "administration",
  ps: "operational_support", pk: "finance",
};
function readApprovedScope(raw: string): ApprovedScope[] | null {
  if (!raw || raw.length > 32768) return null;
  try {
    const config: unknown = JSON.parse(raw);
    const batch = Array.isArray(config);
    const entries: unknown[] = batch ? config : [config];
    if (entries.length < 1 || entries.length > 16) return null;
    const approved: ApprovedScope[] = [];
    for (const row of entries) {
      const keys = ["login_email", "full_name", "position_code", "role_code"];
      if (batch) keys.push("request_id");
      if (!object(row) || !exactKeys(row, keys) ||
          typeof row.login_email !== "string" ||
          typeof row.full_name !== "string" ||
          typeof row.position_code !== "string" ||
          typeof row.role_code !== "string") return null;
      const email = row.login_email.trim().toLowerCase();
      const fullName = row.full_name.trim();
      if (!email || email.length > 254 || !EMAIL.test(email) ||
          !fullName || fullName.length > 200 ||
          !POSITIONS.includes(row.position_code) ||
          !ROLES.includes(row.role_code)) return null;
      let requestId: string | undefined;
      if (batch) {
        if (typeof row.request_id !== "string" || !UUID.test(row.request_id) ||
            BATCH_ROLES[row.position_code] !== row.role_code) return null;
        requestId = row.request_id.toLowerCase();
      }
      if (approved.some((a) => a.email === email ||
          (requestId !== undefined && a.requestId === requestId))) return null;
      approved.push({email, fullName, position: row.position_code,
        role: row.role_code, requestId});
    }
    return approved;
  } catch {
    return null;
  }
}

const FIELDS = [
  "full_name", "display_name", "position_code",
  "position_grade", "official_email", "phone_number",
];

const HEADERS = {
  "Content-Type": "application/json; charset=utf-8",
  "Cache-Control": "no-store",
  "X-Content-Type-Options": "nosniff",
  "Vary": "Origin",
  "Access-Control-Allow-Origin": ORIGIN,
  "Access-Control-Allow-Headers":
    "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Max-Age": "600",
};

function reply(status: number, code: string, extra = {}) {
  return new Response(JSON.stringify({
    success: status >= 200 && status < 300,
    code,
    version: VERSION,
    ...extra,
  }), { status, headers: HEADERS });
}

function object(value: unknown): value is Record<string, unknown> {
  return value !== null &&
    typeof value === "object" && !Array.isArray(value);
}

function exactKeys(value: Record<string, unknown>, keys: string[]) {
  return Object.keys(value).length === keys.length &&
    keys.every(k => Object.hasOwn(value, k));
}

function decodeClaims(token: string) {
  try {
    let payload = token.split(".")[1];
    payload = payload.replace(/-/g, "+").replace(/_/g, "/");
    payload += "=".repeat((4 - payload.length % 4) % 4);
    const bytes = Uint8Array.from(atob(payload), c => c.charCodeAt(0));
    return JSON.parse(new TextDecoder().decode(bytes));
  } catch {
    return null;
  }
}

async function readBody(req: Request) {
  const reader = req.body?.getReader();
  if (!reader) return null;

  const chunks: Uint8Array[] = [];
  let size = 0;

  let timer: ReturnType<typeof setTimeout> | undefined;
  const deadline = new Promise<never>((_, reject) => {
    timer = setTimeout(() => reject(new Error("BODY_TIMEOUT")), 5000);
  });
  try {
    while (true) {
      const { done, value } = await Promise.race([reader.read(), deadline]);
      if (done) break;
      size += value.byteLength;

      if (size > 4096) {
        throw new Error("BODY_TOO_LARGE");
      }
      chunks.push(value);
    }
  } catch (error) {
    void reader.cancel().catch(() => {});
    throw error;
  } finally {
    if (timer !== undefined) clearTimeout(timer);
  }

  const bytes = new Uint8Array(size);
  let offset = 0;

  for (const chunk of chunks) {
    bytes.set(chunk, offset);
    offset += chunk.byteLength;
  }

  return JSON.parse(new TextDecoder("utf-8", {
    fatal: true,
  }).decode(bytes));
}

function validate(body: Record<string, unknown>) {
  if (!exactKeys(body, [
    "operation", "request_id", "login_email",
    "role_code", "profile",
  ])) return null;

  if (typeof body.request_id !== "string" ||
      !UUID.test(body.request_id)) return null;

  if (typeof body.login_email !== "string") return null;

  const email = body.login_email.trim().toLowerCase();

  if (email.length > 254 || !EMAIL.test(email)) return null;

  if (typeof body.role_code !== "string" ||
      !ROLES.includes(body.role_code)) return null;

  if (!object(body.profile)) return null;

  const profile: Record<string, string | null> = {};

  for (const [key, value] of Object.entries(body.profile)) {
    if (!FIELDS.includes(key)) return null;
    if (value !== null && typeof value !== "string") return null;
    profile[key] = typeof value === "string"
      ? value.trim() || null : null;
  }

  if (!profile.full_name ||
      profile.full_name.length > 200) return null;

  if (!profile.position_code ||
      !POSITIONS.includes(profile.position_code)) return null;

  if ((profile.display_name?.length ?? 0) > 100) return null;
  if ((profile.position_grade?.length ?? 0) > 30) return null;

  if (profile.official_email &&
      (profile.official_email.length > 254 ||
       !EMAIL.test(profile.official_email))) return null;

  if (profile.phone_number &&
      (profile.phone_number.length > 30 ||
       !/^[+]?[0-9][0-9 ()-]*$/.test(profile.phone_number))) return null;

  return {
    requestId: body.request_id.toLowerCase(),
    email,
    role: body.role_code,
    profile,
  };
}

Deno.serve(async (req) => {
  let stage = "request";
  try {
    const origin = req.headers.get("origin");

    if (origin && origin !== ORIGIN) {
      return reply(403, "ORIGIN_DENIED");
    }

    if (req.method === "OPTIONS") {
      return new Response(null, {
        status: 204, headers: HEADERS,
      });
    }

    if (req.method !== "POST") {
      return reply(405, "METHOD_NOT_ALLOWED");
    }

    if (URL !== PRODUCTION_URL || !ANON) {
      return reply(503, "SERVICE_UNAVAILABLE");
    }

    const header = req.headers.get("authorization") ?? "";
    const match = /^Bearer\s+(\S+)$/i.exec(header);
    const token = match?.[1];

    if (!token || token.length > 16384 ||
        token.split(".").length !== 3) {
      return reply(401, "AUTHENTICATION_REQUIRED");
    }

    const client = createClient(URL, ANON, {
      global: {
        fetch: boundedFetch(10000),
        headers: { Authorization: `Bearer ${token}` },
      },
      auth: {
        persistSession: false,
        autoRefreshToken: false,
        detectSessionInUrl: false,
      },
    });

    stage = "auth";
    const { data: identity, error: authError } =
      await client.auth.getUser(token);

    if (authError || !identity.user) {
      console.warn("UPP ONE: auth rejected or unavailable");
      return reply(401, "INVALID_SESSION");
    }

    stage = "authorization";
    const { data: authorized, error: permissionError } =
      await client.rpc("authorize_account_operation", {
        p_operation: "create",
      });

    if (permissionError || authorized !== true) {
      console.warn("UPP ONE: authorization rejected or unavailable");
      return reply(403, "ACCESS_DENIED");
    }

    const claims = decodeClaims(token);

    if (!claims ||
        claims.sub !== identity.user.id ||
        claims.role !== "authenticated" ||
        typeof claims.session_id !== "string" ||
        !UUID.test(claims.session_id) ||
        !Array.isArray(claims.amr) ||
        claims.amr.length === 0 ||
        !claims.amr.every((a: unknown) =>
          object(a) && a.method === "password")) {
      return reply(403, "PASSWORD_SESSION_REQUIRED");
    }

    const contentType = req.headers.get("content-type") ?? "";

    if (contentType.split(";")[0].trim().toLowerCase()
        !== "application/json") {
      return reply(415, "UNSUPPORTED_CONTENT_TYPE");
    }

    stage = "body";
    let body;

    try {
      body = await readBody(req);
    } catch (error) {
      if (error instanceof Error && error.message === "BODY_TIMEOUT") {
        return reply(408, "BODY_TIMEOUT");
      }
      return error instanceof Error &&
        error.message === "BODY_TOO_LARGE"
        ? reply(413, "PAYLOAD_TOO_LARGE")
        : reply(400, "INVALID_JSON");
    }

    if (!object(body)) {
      return reply(400, "INVALID_REQUEST");
    }

    // Read the gate and scope for each authorized request, not just at startup.
    // An in-flight registration cannot be cancelled by changing configuration.
    const approvedScope = readApprovedScope(
      Deno.env.get("UPP_PRODUCTION_STAFF_ONBOARDING_SCOPE") ?? "",
    );
    const registrationEnabled = URL === PRODUCTION_URL && !!ANON && !!SERVICE &&
      Deno.env.get("UPP_PRODUCTION_STAFF_ONBOARDING_ENABLED") === "true" &&
      approvedScope !== null;

    if (body.operation === "check_access") {
      if (!exactKeys(body, ["operation"])) {
        return reply(400, "INVALID_REQUEST");
      }

      return reply(200, "AUTHORIZED", {
        function: "manage-staff-accounts",
        authorized: true,
        permission: "accounts.create",
        account_mutations_enabled: registrationEnabled,
      });
    }

    // The roster is never exposed before the same password-session and
    // accounts.create authorization checks used for single onboarding.
    if (body.operation === "batch_preview") {
      if (!exactKeys(body, ["operation"])) return reply(400, "INVALID_REQUEST");
      if (!SERVICE || !approvedScope ||
          !approvedScope.every((a) => a.requestId !== undefined)) {
        return reply(409, "BATCH_SCOPE_UNAVAILABLE");
      }
      const roster = approvedScope.map((a) => ({
        request_id: a.requestId, login_email: a.email, full_name: a.fullName,
        position_code: a.position, role_code: a.role,
      }));
      const admin = createClient(URL, SERVICE, {
        global: { fetch: boundedFetch(20000) },
        auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
      });
      const {data, error} = await admin.rpc("preview_staff_onboarding_batch", {
        p_actor_user_id: identity.user.id,
        p_actor_session_id: claims.session_id,
        p_roster: roster,
      });
      if (error || !Array.isArray(data) || data.length !== roster.length) {
        return reply(503, "BATCH_PREVIEW_UNAVAILABLE");
      }
      const rows = roster.map((row) => {
        const matches = data.filter((r: unknown) => object(r) && r.request_id === row.request_id);
        if (matches.length !== 1 || !object(matches[0]) ||
            !["ready", "reserved", "completed", "blocked"].includes(String(matches[0].status))) {
          throw new Error("INVALID_BATCH_PREVIEW");
        }
        return {...row, status: matches[0].status};
      });
      return reply(200, "BATCH_PREVIEW", {
        account_mutations_enabled: registrationEnabled, rows,
      });
    }

    const operation = body.operation;

    if (operation !== "validate_registration" &&
        operation !== "register_staff" &&
        operation !== "registration_status") {
      return reply(400, "UNSUPPORTED_OPERATION");
    }

    if (operation !== "registration_status") {
      const validated = validate(body);

      if (!validated) {
        return reply(400, "INVALID_REGISTRATION_DATA");
      }

      // The exact approved server scope must match on BOTH validation and write.
      // No role or scope is trusted merely because an earlier validation succeeded.
      if (registrationEnabled && !approvedScope?.some((a) =>
          validated.email === a.email && validated.role === a.role &&
          validated.profile.position_code === a.position &&
          validated.profile.full_name === a.fullName &&
          (a.requestId === undefined ||
            (validated.requestId === a.requestId &&
             exactKeys(validated.profile, ["full_name", "position_code"]))))) {
        return reply(403, "PRODUCTION_SCOPE_DENIED");
      }
      if (operation === "validate_registration") {
        return reply(200, "REGISTRATION_DATA_VALID", {
          request_id: validated.requestId,
          account_mutations_enabled: registrationEnabled,
        });
      }
    } else {
      if (!exactKeys(body, ["operation", "request_id"]) ||
          typeof body.request_id !== "string" ||
          !UUID.test(body.request_id)) {
        return reply(400, "INVALID_REQUEST");
      }
    }

    // Status checks are read-only; allow the authenticated request owner to
    // reconcile a previous attempt even after the invitation gate is closed.
    if (operation === "register_staff" && !registrationEnabled) {
      return reply(403, "REGISTRATION_DISABLED");
    }

    if (!SERVICE) {
      return reply(503, "SERVICE_UNAVAILABLE");
    }

    stage = "registration";
    const admin = createClient(URL, SERVICE, {
      global: { fetch: boundedFetch(20000) },
      auth: {
        persistSession: false,
        autoRefreshToken: false,
        detectSessionInUrl: false,
      },
    });

    const requestId = String(body.request_id).toLowerCase();

    const actor = {
      p_actor_user_id: identity.user.id,
      p_actor_session_id: claims.session_id,
      p_request_id: requestId,
    };

    async function getState() {
      const { data, error } = await admin.rpc(
        "get_staff_registration_state", actor,
      );
      if (error || !object(data)) {
        throw new Error("STATE_UNAVAILABLE");
      }
      return data;
    }

    async function advance(
      claim: string,
      action: string,
      target: string | null = null,
    ) {
      const { data, error } = await admin.rpc(
        "advance_staff_registration", {
          ...actor,
          p_claim_id: claim,
          p_operation: action,
          p_target_user_id: target,
        },
      );

      if (error || typeof data !== "string") {
        throw new Error("STATE_OPERATION_FAILED");
      }
      return data;
    }

    if (operation === "registration_status") {
      const state = await getState();

      return reply(200, "REGISTRATION_STATUS", {
        request_id: requestId,
        status: state.status,
      });
    }

    const input = validate(body)!;

    const { data: reserved, error: reserveError } =
      await client.rpc("reserve_staff_registration", {
        p_request_id: requestId,
        p_login_email: input.email,
        p_role_code: input.role,
        p_profile: input.profile,
      });

    if (reserveError) {
      return reply(409, "RESERVATION_REJECTED");
    }

    if (reserved === "completed") {
      return reply(200, "REGISTRATION_COMPLETED", {
        request_id: requestId,
      });
    }

    // Recover an existing, previously bound Auth target.
    if (reserved === "auth_created" ||
        reserved === "recovery_required") {
      const state = await getState();

      if (typeof state.claim_id !== "string" ||
          typeof state.target_user_id !== "string") {
        return reply(409, "MANUAL_RECOVERY_REQUIRED");
      }

      const result = await advance(
        state.claim_id, "complete",
      );

      if (result !== "completed") {
        return reply(409, "MANUAL_RECOVERY_REQUIRED");
      }

      return reply(200, "REGISTRATION_COMPLETED", {
        request_id: requestId,
      });
    }

    if (reserved !== "reserved") {
      return reply(409, "REGISTRATION_IN_PROGRESS");
    }

    const claim = crypto.randomUUID();
    const claimed = await advance(claim, "claim");

    if (claimed !== "claimed") {
      return reply(409, "REGISTRATION_IN_PROGRESS");
    }

    try {
      const state = await getState();

      if (state.status !== "processing" ||
          state.claim_id !== claim) {
        throw new Error("CLAIM_MISMATCH");
      }

      const { data: invitation, error: inviteError } =
        await admin.auth.admin.inviteUserByEmail(
          input.email, {
            redirectTo: REDIRECT,
            data: {
              upp_one_registration_request_id: requestId,
              upp_one_registration_claim_id: claim,
            },
          },
        );

      const target = invitation?.user;

      if (inviteError || !target ||
          !UUID.test(target.id) ||
          target.email?.trim().toLowerCase() !== input.email ||
          target.id === identity.user.id ||
          !("invited_at" in target) ||
          typeof target.invited_at !== "string" || !target.invited_at ||
          typeof state.claimed_at !== "string" ||
          !Number.isFinite(Date.parse(target.created_at)) ||
          Date.parse(target.created_at) <
            Date.parse(state.claimed_at) ||
          target.user_metadata?.upp_one_registration_request_id
            !== requestId ||
          target.user_metadata?.upp_one_registration_claim_id
            !== claim) {
        throw new Error("AUTH_OWNERSHIP_UNCERTAIN");
      }

      // Only trusted backend sets app_metadata.
      const { error: metadataError } =
        await admin.auth.admin.updateUserById(target.id, {
          app_metadata: {
            upp_one_registration_request_id: requestId,
            upp_one_registration_claim_id: claim,
          },
        });

      if (metadataError) {
        throw new Error("AUTH_METADATA_FAILED");
      }

      if (await advance(claim, "bind_auth", target.id)
          !== "auth_created") {
        throw new Error("AUTH_BINDING_FAILED");
      }

      if (await advance(claim, "complete") !== "completed") {
        throw new Error("PROVISIONING_FAILED");
      }

      return reply(200, "REGISTRATION_COMPLETED", {
        request_id: requestId,
        account_status: "pending",
      });

    } catch {
      // Never delete Auth accounts or blindly retry an invitation.
      try {
        const state = await getState();

        if (state.status === "completed") {
          return reply(200, "REGISTRATION_COMPLETED", {
            request_id: requestId,
          });
        }

        await advance(claim, "mark_recovery");
      } catch {
        // Unknown outcome stays blocked for reconciliation.
      }

      return reply(409, "REGISTRATION_RECOVERY_REQUIRED", {
        request_id: requestId,
      });
    }

  } catch {
    console.warn("UPP ONE: operation unavailable at " + stage);
    return reply(503, "OPERATION_UNAVAILABLE");
  }
});


