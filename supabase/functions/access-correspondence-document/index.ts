
import { createClient } from "npm:@supabase/supabase-js@2.49.4";

// =====================================================
// UPP ONE
// MODULE 3.4B-2
// SECURE DOCUMENT ACCESS EDGE FUNCTION
// Version: 1.0
// =====================================================

const BUCKET = "upp-documents";

const SIGNED_URL_EXPIRY = 60;

const MAX_REQUEST_SIZE = 4096;

const ALLOWED_ORIGIN =
  "https://sebutpro-my.github.io";

const UUID_PATTERN =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const CORS_HEADERS = {

  "Access-Control-Allow-Origin":
    ALLOWED_ORIGIN,

  "Access-Control-Allow-Headers":
    "authorization, apikey, content-type, x-client-info",

  "Access-Control-Allow-Methods":
    "POST, OPTIONS",

  "Access-Control-Max-Age":
    "600",

  "Cache-Control":
    "no-store, no-cache, must-revalidate",

  "Pragma":
    "no-cache",

  "Vary":
    "Origin",

  "X-Content-Type-Options":
    "nosniff",

  "Referrer-Policy":
    "no-referrer",

};

// =====================================================
// 01. RESPONSE HELPER
// =====================================================

function respond(
  status: number,
  body: Record<string, unknown>,
): Response {

  return new Response(
    JSON.stringify(body),
    {
      status,
      headers: {
        ...CORS_HEADERS,

        "Content-Type":
          "application/json; charset=utf-8",
      },
    },
  );

}

// =====================================================
// 02. REQUEST ERROR
// =====================================================

class RequestError extends Error {

  status: number;

  code: string;

  constructor(
    status: number,
    code: string,
  ) {

    super(code);

    this.status = status;

    this.code = code;

  }

}

// =====================================================
// 03. DOCUMENT ACCESS REQUEST
// =====================================================

type DocumentAction =
  | "preview"
  | "download";

interface DocumentAccessRequest {

  correspondence_id: string;

  document_id: string;

  action: DocumentAction;

}

// =====================================================
// 04. BOUNDED REQUEST READING
// =====================================================

async function readRequest(
  request: Request,
): Promise<DocumentAccessRequest> {

  const contentType =
    request.headers.get(
      "content-type",
    )?.split(";")[0]
      .trim()
      .toLowerCase();

  if (
    contentType !== "application/json"
  ) {

    throw new RequestError(
      415,
      "JSON_REQUIRED",
    );

  }

  const declaredLength =
    request.headers.get(
      "content-length",
    );

  if (declaredLength !== null) {

    const size =
      Number(declaredLength);

    if (
      !Number.isSafeInteger(size) ||
      size < 1
    ) {

      throw new RequestError(
        400,
        "INVALID_REQUEST_SIZE",
      );

    }

    if (size > MAX_REQUEST_SIZE) {

      throw new RequestError(
        413,
        "REQUEST_TOO_LARGE",
      );

    }

  }

  if (!request.body) {

    throw new RequestError(
      400,
      "EMPTY_REQUEST",
    );

  }

  const reader =
    request.body.getReader();

  const chunks: Uint8Array[] = [];

  let total = 0;

  try {

    while (true) {

      const {
        done,
        value,
      } = await reader.read();

      if (done) break;

      total += value.byteLength;

      if (total > MAX_REQUEST_SIZE) {

        await reader.cancel()
          .catch(() => undefined);

        throw new RequestError(
          413,
          "REQUEST_TOO_LARGE",
        );

      }

      chunks.push(value);

    }

  } finally {

    reader.releaseLock();

  }

  if (total === 0) {

    throw new RequestError(
      400,
      "EMPTY_REQUEST",
    );

  }

  const bytes =
    new Uint8Array(total);

  let offset = 0;

  for (const chunk of chunks) {

    bytes.set(
      chunk,
      offset,
    );

    offset += chunk.byteLength;

  }

  let data: Record<string, unknown>;

  try {

    data = JSON.parse(
      new TextDecoder(
        "utf-8",
        { fatal: true },
      ).decode(bytes),
    );

  } catch {

    throw new RequestError(
      400,
      "INVALID_JSON_REQUEST",
    );

  }

  if (
    !data ||
    typeof data !== "object" ||
    Array.isArray(data)
  ) {

    throw new RequestError(
      400,
      "INVALID_ACCESS_REQUEST",
    );

  }

  // Reject unexpected request parameters.
  // Storage paths, bucket names and signed URL
  // expiry values must never be client-controlled.

  const allowedFields = new Set([
    "correspondence_id",
    "document_id",
    "action",
  ]);

  if (
    Object.keys(data).length !== 3 ||
    Object.keys(data).some(
      (key) => !allowedFields.has(key),
    )
  ) {

    throw new RequestError(
      400,
      "INVALID_REQUEST_FIELDS",
    );

  }

  const correspondenceId =
    data.correspondence_id;

  const documentId =
    data.document_id;

  const action =
    data.action;

  if (
    typeof correspondenceId !== "string" ||
    !UUID_PATTERN.test(correspondenceId) ||
    typeof documentId !== "string" ||
    !UUID_PATTERN.test(documentId)
  ) {

    throw new RequestError(
      400,
      "INVALID_DOCUMENT_IDENTITY",
    );

  }

  if (
    action !== "preview" &&
    action !== "download"
  ) {

    throw new RequestError(
      400,
      "INVALID_DOCUMENT_ACTION",
    );

  }

  return {

    correspondence_id:
      correspondenceId.toLowerCase(),

    document_id:
      documentId.toLowerCase(),

    action,

  };

}

// =====================================================
// 05. VERIFIED SESSION CLAIMS
// =====================================================

// This helper is only called after the original
// access token has been verified by Supabase Auth.
// It does not independently verify JWT signatures.

function validateVerifiedSession(
  token: string,
  verifiedUserId: string,
): void {

  try {

    const parts =
      token.split(".");

    if (parts.length !== 3) {

      throw new Error(
        "Invalid JWT",
      );

    }

    let payload = parts[1]

      .replace(/-/g, "+")

      .replace(/_/g, "/");

    payload += "=".repeat(
      (4 - payload.length % 4) % 4,
    );

    const decoded =
      Uint8Array.from(

        atob(payload),

        (character) =>
          character.charCodeAt(0),

      );

    const claims = JSON.parse(

      new TextDecoder().decode(
        decoded,
      ),

    );

    if (

      !claims ||

      typeof claims !== "object" ||

      claims.role !== "authenticated" ||

      claims.sub !== verifiedUserId ||

      typeof claims.session_id !== "string" ||

      !UUID_PATTERN.test(
        claims.session_id,
      ) ||

      typeof claims.exp !== "number" ||

      !Number.isSafeInteger(
        claims.exp,
      ) ||

      claims.exp <= Date.now() / 1000 ||

      !Array.isArray(
        claims.amr,
      ) ||

      claims.amr.length === 0 ||

      !claims.amr.every(

        (entry: unknown) =>

          entry !== null &&

          typeof entry === "object" &&

          (entry as Record<string, unknown>)
            .method === "password",

      )

    ) {

      throw new Error(
        "Unauthorized session",
      );

    }

  } catch {

    throw new RequestError(
      401,
      "INVALID_AUTH_SESSION",
    );

  }

}

// =====================================================
// 06. MAIN EDGE FUNCTION
// =====================================================

Deno.serve(async (request: Request) => {

  // ===================================================
  // A. ORIGIN VALIDATION
  // ===================================================

  const origin =
    request.headers.get("origin");

  if (

    origin !== null &&

    origin !== ALLOWED_ORIGIN

  ) {

    return respond(403, {

      success: false,

      code: "ORIGIN_NOT_ALLOWED",

    });

  }

  // ===================================================
  // B. HTTP METHOD VALIDATION
  // ===================================================

  if (request.method === "OPTIONS") {

    return new Response(null, {

      status: 204,

      headers: CORS_HEADERS,

    });

  }

  if (request.method !== "POST") {

    return respond(405, {

      success: false,

      code: "METHOD_NOT_ALLOWED",

    });

  }

  // ===================================================
  // C. DOCUMENT ACCESS RELEASE GATE
  // Default: access disabled.
  // Independent of the document upload gate.
  // ===================================================

  if (

    Deno.env.get(
      "UPP_DOCUMENT_ACCESS_ENABLED",
    ) !== "true"

  ) {

    return respond(503, {

      success: false,

      code: "DOCUMENT_ACCESS_DISABLED",

      retryable: false,

    });

  }

  try {

    // =================================================
    // D. REQUIRED SERVER CONFIGURATION
    // =================================================

    const supabaseUrl =
      Deno.env.get(
        "SUPABASE_URL",
      );

    const anonKey =
      Deno.env.get(
        "SUPABASE_ANON_KEY",
      );

    const serviceKey =
      Deno.env.get(
        "SUPABASE_SERVICE_ROLE_KEY",
      );

    if (

      !supabaseUrl ||

      !anonKey ||

      !serviceKey

    ) {

      throw new RequestError(
        503,
        "SERVICE_CONFIGURATION_ERROR",
      );

    }

    // =================================================
    // E. AUTHENTICATE CALLER
    // =================================================

    const authorization =
      request.headers.get(
        "authorization",
      );

    const match =
      authorization?.match(
        /^Bearer\s+(\S+)$/i,
      );

    if (!match) {

      throw new RequestError(
        401,
        "AUTHENTICATION_REQUIRED",
      );

    }

    const token = match[1];

    const userClient = createClient(

      supabaseUrl,

      anonKey,

      {

        global: {

          headers: {

            Authorization:
              `Bearer ${token}`,

          },

        },

        auth: {

          persistSession: false,

          autoRefreshToken: false,

          detectSessionInUrl: false,

        },

      },

    );

    const {

      data: userData,

      error: userError,

    } = await userClient.auth.getUser(
      token,
    );

    if (

      userError ||

      !userData.user

    ) {

      throw new RequestError(
        401,
        "INVALID_AUTHENTICATION",
      );

    }

    validateVerifiedSession(

      token,

      userData.user.id,

    );

    // =================================================
    // F. VALIDATE ACCESS REQUEST
    // =================================================

    const accessRequest =
      await readRequest(request);

    // =================================================
    // G. AUTHORIZE DOCUMENT ACCESS
    // Execute RPC using the authenticated user context.
    // Never use service_role for this authorization.
    // =================================================

    const {

      data: allowed,

      error: authorizationError,

    } = await userClient.rpc(

      "authorize_correspondence_document_access",

      {

        p_correspondence_id:
          accessRequest.correspondence_id,

        p_document_id:
          accessRequest.document_id,

        p_action:
          accessRequest.action,

      },

    );

    if (authorizationError) {

      if (

        authorizationError.code === "42501" ||

        authorizationError.code === "P0002"

      ) {

        throw new RequestError(
          403,
          "DOCUMENT_ACCESS_DENIED",
        );

      }

      throw new RequestError(
        503,
        "AUTHORIZATION_UNAVAILABLE",
      );

    }

    if (allowed !== true) {

      throw new RequestError(
        403,
        "DOCUMENT_ACCESS_DENIED",
      );

    }

    // Recheck token expiry before issuing access.

    validateVerifiedSession(

      token,

      userData.user.id,

    );

    // =================================================
    // H. DERIVE TRUSTED STORAGE PATH
    // =================================================

    const storagePath =

      `correspondence/` +

      `${accessRequest.correspondence_id}/` +

      `${accessRequest.document_id}.pdf`;

    // =================================================
    // I. CREATE TRUSTED BACKEND CLIENT
    // Do not forward the user's Authorization header.
    // =================================================

    const backendClient = createClient(

      supabaseUrl,

      serviceKey,

      {

        auth: {

          persistSession: false,

          autoRefreshToken: false,

          detectSessionInUrl: false,

        },

      },

    );

    // =================================================
    // J. ISSUE SHORT-LIVED SIGNED URL
    // =================================================

    const {

      data: signedData,

      error: signedError,

    } = await backendClient.storage

      .from(BUCKET)

      .createSignedUrl(

        storagePath,

        SIGNED_URL_EXPIRY,

        {

          download:
            accessRequest.action === "download",

        },

      );

    if (

      signedError ||

      !signedData ||

      typeof signedData.signedUrl !== "string" ||

      !signedData.signedUrl

    ) {

      throw new RequestError(
        503,
        "DOCUMENT_ACCESS_UNAVAILABLE",
      );

    }

    // Verify signed URL origin and expected path.

    let signedUrl: URL;

    try {

      signedUrl =
        new URL(
          signedData.signedUrl,
        );

      const expectedOrigin =
        new URL(
          supabaseUrl,
        ).origin;

      const expectedPath =

        `/storage/v1/object/sign/` +

        `${BUCKET}/${storagePath}`;

      if (

        signedUrl.protocol !== "https:" ||

        signedUrl.origin !== expectedOrigin ||

        signedUrl.username !== "" ||

        signedUrl.password !== "" ||

        signedUrl.pathname !== expectedPath ||

        !signedUrl.searchParams.get("token")

      ) {

        throw new Error(
          "Invalid signed URL",
        );

      }

    } catch {

      throw new RequestError(
        503,
        "INVALID_SIGNED_URL",
      );

    }

    // =================================================
    // K. FINAL RELEASE GATE CHECK
    // =================================================

    if (

      Deno.env.get(
        "UPP_DOCUMENT_ACCESS_ENABLED",
      ) !== "true"

    ) {

      return respond(503, {

        success: false,

        code: "DOCUMENT_ACCESS_DISABLED",

        retryable: false,

      });

    }

    // =================================================
    // L. SUCCESS RESPONSE
    // Never log or persist signed URLs.
    // =================================================

    return respond(200, {

      success: true,

      correspondence_id:
        accessRequest.correspondence_id,

      document_id:
        accessRequest.document_id,

      action:
        accessRequest.action,

      signed_url:
        signedUrl.toString(),

      expires_in:
        SIGNED_URL_EXPIRY,

    });

  } catch (error) {

    if (error instanceof RequestError) {

      return respond(error.status, {

        success: false,

        code:
          error.code,

        retryable:
          error.status === 503,

      });

    }

    // Never expose credentials, JWTs,
    // signed URLs, storage paths or SQL errors.

    console.error(
      "UPP ONE document access request failed",
    );

    return respond(503, {

      success: false,

      code: "DOCUMENT_ACCESS_UNCONFIRMED",

      retryable: true,

    });

  }

});
