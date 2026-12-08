
/**
 * ============================================
 * UPP ONE
 * MODULE 1.5B-2B-8C-1
 * SECURE EDGE FUNCTION FOUNDATION
 *
 * Function: manage-staff-accounts
 *
 * Authorization verification only.
 * Account mutations are not enabled.
 * ============================================
 */

import { createClient } from "npm:@supabase/supabase-js@2.49.4";

// ============================================
// 01. SERVER ENVIRONMENT
// ============================================

const SUPABASE_URL =
  Deno.env.get("SUPABASE_URL") ?? "";

const SUPABASE_ANON_KEY =
  Deno.env.get("SUPABASE_ANON_KEY") ?? "";

const ALLOWED_ORIGIN =
  "https://sebutpro-my.github.io";

const FUNCTION_VERSION =
  "1.5B-2B-8C-1";

// ============================================
// 02. RESPONSE HELPERS
// ============================================

function responseHeaders(
  origin: string | null,
): Headers {

  const headers = new Headers({

    "Content-Type":
      "application/json; charset=utf-8",

    "Cache-Control":
      "no-store",

    "X-Content-Type-Options":
      "nosniff",

    "Vary":
      "Origin",

  });

  if (origin === ALLOWED_ORIGIN) {

    headers.set(
      "Access-Control-Allow-Origin",
      ALLOWED_ORIGIN,
    );

    headers.set(
      "Access-Control-Allow-Headers",
      "authorization, apikey, content-type, x-client-info",
    );

    headers.set(
      "Access-Control-Allow-Methods",
      "POST, OPTIONS",
    );

    headers.set(
      "Access-Control-Max-Age",
      "600",
    );

  }

  return headers;

}

function jsonResponse(

  origin: string | null,

  status: number,

  body: Record<string, unknown>,

): Response {

  return new Response(

    JSON.stringify(body),

    {

      status,

      headers: responseHeaders(origin),

    },

  );

}

function errorResponse(

  origin: string | null,

  status: number,

  code: string,

  message: string,

): Response {

  return jsonResponse(

    origin,

    status,

    {

      success: false,

      code,

      message,

    },

  );

}

// ============================================
// 03. BEARER TOKEN VALIDATION
// ============================================

function getBearerToken(
  request: Request,
): string | null {

  const authorization =
    request.headers.get("Authorization");

  if (!authorization) {

    return null;

  }

  const match =
    /^Bearer\s+(\S+)$/i.exec(
      authorization.trim(),
    );

  if (!match) {

    return null;

  }

  const token = match[1];

  if (
    token.length > 16384 ||
    token.split(".").length !== 3
  ) {

    return null;

  }

  return token;

}

// ============================================
// 04. REQUEST HANDLER
// ============================================

Deno.serve(async (request: Request) => {

  const origin =
    request.headers.get("Origin");

  try {

    // ----------------------------------------
    // A. ORIGIN RESTRICTION
    // ----------------------------------------

    if (
      origin !== null &&
      origin !== ALLOWED_ORIGIN
    ) {

      return errorResponse(

        origin,

        403,

        "ORIGIN_DENIED",

        "Request origin is not allowed.",

      );

    }

    // ----------------------------------------
    // B. CORS PREFLIGHT
    // ----------------------------------------

    if (request.method === "OPTIONS") {

      return new Response(null, {

        status: 204,

        headers: responseHeaders(origin),

      });

    }

    // ----------------------------------------
    // C. HTTP METHOD RESTRICTION
    // ----------------------------------------

    if (request.method !== "POST") {

      return errorResponse(

        origin,

        405,

        "METHOD_NOT_ALLOWED",

        "Only POST requests are allowed.",

      );

    }

    // ----------------------------------------
    // D. SERVER CONFIGURATION
    // ----------------------------------------

    if (
      !SUPABASE_URL ||
      !SUPABASE_ANON_KEY
    ) {

      return errorResponse(

        origin,

        503,

        "SERVICE_UNAVAILABLE",

        "Server configuration is unavailable.",

      );

    }

    // ----------------------------------------
    // E. REQUIRE USER ACCESS TOKEN
    // ----------------------------------------

    const token =
      getBearerToken(request);

    if (!token) {

      return errorResponse(

        origin,

        401,

        "AUTHENTICATION_REQUIRED",

        "A valid user session is required.",

      );

    }

    // ----------------------------------------
    // F. USER-SCOPED SUPABASE CLIENT
    // ----------------------------------------

    const userClient = createClient(

      SUPABASE_URL,

      SUPABASE_ANON_KEY,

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

    // ----------------------------------------
    // G. VERIFY USER JWT WITH AUTH SERVER
    // ----------------------------------------

    const {

      data: userData,

      error: userError,

    } = await userClient.auth.getUser(token);

    if (
      userError ||
      !userData.user
    ) {

      return errorResponse(

        origin,

        401,

        "INVALID_SESSION",

        "The user session is invalid.",

      );

    }

    // ----------------------------------------
    // H. VERIFY DATABASE AUTHORIZATION
    // ----------------------------------------

    const {

      data: authorized,

      error: authorizationError,

    } = await userClient.rpc(

      "authorize_account_operation",

      {

        p_operation: "create",

      },

    );

    if (
      authorizationError ||
      authorized !== true
    ) {

      return errorResponse(

        origin,

        403,

        "ACCESS_DENIED",

        "Account registration access denied.",

      );

    }

    // ----------------------------------------
    // I. VALIDATE CONTENT TYPE
    // ----------------------------------------

    const contentType =

      (
        request.headers.get("Content-Type") ??
        ""
      )

        .split(";")[0]

        .trim()

        .toLowerCase();

    if (
      contentType !== "application/json"
    ) {

      return errorResponse(

        origin,

        415,

        "INVALID_CONTENT_TYPE",

        "Application JSON is required.",

      );

    }

    // ----------------------------------------
    // J. BOUNDED REQUEST BODY
    // ----------------------------------------

    const maxBodyBytes = 4096;

    const reader =
      request.body?.getReader();

    if (!reader) {

      return errorResponse(

        origin,

        400,

        "INVALID_REQUEST",

        "A request body is required.",

      );

    }

    const decoder = new TextDecoder();

    let receivedBytes = 0;

    let rawBody = "";

    try {

      while (true) {

        const { done, value } =
          await reader.read();

        if (done) {

          break;

        }

        receivedBytes += value.byteLength;

        if (
          receivedBytes > maxBodyBytes
        ) {

          await reader.cancel();

          return errorResponse(

            origin,

            413,

            "REQUEST_TOO_LARGE",

            "Request size exceeded.",

          );

        }

        rawBody += decoder.decode(

          value,

          { stream: true },

        );

      }

      rawBody += decoder.decode();

    } finally {

      reader.releaseLock();

    }

    // ----------------------------------------
    // K. VALIDATE JSON REQUEST
    // ----------------------------------------

    let body: unknown;

    try {

      body = JSON.parse(rawBody);

    } catch {

      return errorResponse(

        origin,

        400,

        "INVALID_JSON",

        "Invalid JSON request.",

      );

    }

    if (

      body === null ||

      typeof body !== "object" ||

      Array.isArray(body)

    ) {

      return errorResponse(

        origin,

        400,

        "INVALID_REQUEST",

        "Invalid request object.",

      );

    }

    const payload =
      body as Record<string, unknown>;

    if (

      Object.keys(payload).length !== 1 ||

      payload.operation !== "check_access"

    ) {

      return errorResponse(

        origin,

        400,

        "UNSUPPORTED_OPERATION",

        "This operation is not enabled.",

      );

    }

    // ----------------------------------------
    // L. AUTHORIZATION SUCCESS
    // ----------------------------------------

    return jsonResponse(

      origin,

      200,

      {

        success: true,

        code: "AUTHORIZED",

        function: "manage-staff-accounts",

        version: FUNCTION_VERSION,

        authorized: true,

        permission: "accounts.create",

        account_mutations_enabled: false,

      },

    );

  } catch {

    // Never return tokens, keys, raw errors
    // or sensitive request information.

    return errorResponse(

      origin,

      500,

      "INTERNAL_ERROR",

      "Unable to process the request.",

    );

  }

});
