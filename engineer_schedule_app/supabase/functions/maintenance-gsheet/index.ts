import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const SPREADSHEET_ID = "1BmqLjvGAGvNZz5BmorwIE_J_WUcpQ_SXU9h-K7oFZww";
const SPREADSHEET_NAME = "Thenpandian Group - Maintenance Complaint Tracker";
const SPREADSHEET_URL =
  `https://docs.google.com/spreadsheets/d/${SPREADSHEET_ID}/edit`;

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
};

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function hasTabPermission(
  role: string,
  permissions: Record<string, unknown> | null | undefined,
  action: "view" | "edit" | "delete",
): boolean {
  const isAdmin = role === "admin";
  if (!permissions || typeof permissions !== "object") {
    return isAdmin;
  }
  const tab = permissions["division_complaints"];
  if (!tab || typeof tab !== "object") {
    return isAdmin;
  }
  const map = tab as Record<string, unknown>;
  const canEdit = map["edit"] === true;
  const canDelete = map["delete"] === true;
  const canView = map["view"] === true || canEdit || canDelete;

  if (action === "view") return canView;
  if (action === "edit") return canEdit;
  return canDelete;
}

function isValidAppsScriptUrl(raw: string): boolean {
  try {
    const u = new URL(raw.trim());
    return (
      u.protocol === "https:" &&
      u.hostname === "script.google.com" &&
      u.pathname.startsWith("/macros/s/") &&
      (u.pathname.endsWith("/exec") || u.pathname.endsWith("/dev"))
    );
  } catch {
    return false;
  }
}

async function resolveWebAppUrl(
  supabaseAdmin: ReturnType<typeof createClient>,
): Promise<string | null> {
  const envUrl = (Deno.env.get("GSHEET_WEBAPP_URL") ?? "").trim();
  if (envUrl && isValidAppsScriptUrl(envUrl)) {
    return envUrl;
  }

  try {
    const { data, error } = await supabaseAdmin
      .from("app_integrations")
      .select("config")
      .eq("key", "maintenance_gsheet")
      .maybeSingle();

    if (!error && data?.config && typeof data.config === "object") {
      const candidate = String(
        (data.config as Record<string, unknown>)["webapp_url"] ?? "",
      ).trim();
      if (candidate && isValidAppsScriptUrl(candidate)) {
        return candidate;
      }
    }
  } catch {
    // Table may not exist if relying strictly on GSHEET_WEBAPP_URL secret.
  }

  return null;
}

async function callAppsScript(
  webappUrl: string,
  method: "GET" | "POST",
  action: string,
  payload?: unknown,
): Promise<{ ok: boolean; data?: unknown; error?: string }> {
  const apiSecret = (Deno.env.get("GSHEET_API_SECRET") ?? "").trim();
  const separator = webappUrl.includes("?") ? "&" : "?";

  let res: Response;
  if (method === "GET") {
    const params = new URLSearchParams({ action });
    if (apiSecret) params.set("secret", apiSecret);
    res = await fetch(`${webappUrl}${separator}${params.toString()}`, {
      method: "GET",
      redirect: "follow",
      signal: AbortSignal.timeout(25000),
    });
  } else {
    const bodyObj: Record<string, unknown> = {
      action,
      payload: payload ?? {},
    };
    if (apiSecret) bodyObj["secret"] = apiSecret;

    res = await fetch(webappUrl, {
      method: "POST",
      headers: { "Content-Type": "text/plain;charset=utf-8" },
      body: JSON.stringify(bodyObj),
      redirect: "follow",
      signal: AbortSignal.timeout(25000),
    });
  }

  const rawText = await res.text();
  const trimmed = rawText.trim();

  if (
    trimmed.startsWith("<!DOCTYPE") ||
    trimmed.startsWith("<html") ||
    trimmed.startsWith("<HTML")
  ) {
    throw new Error(
      "Google Apps Script returned an HTML login/error page instead of JSON. Ensure the Web App is deployed with 'Execute as: Me' and 'Who has access: Anyone', and uses the /exec URL.",
    );
  }

  let parsed: Record<string, unknown>;
  try {
    parsed = JSON.parse(trimmed) as Record<string, unknown>;
  } catch {
    throw new Error(
      `Unexpected non-JSON response from Apps Script (HTTP ${res.status}): ${trimmed.slice(0, 180)}`,
    );
  }

  if (parsed["ok"] !== true) {
    throw new Error(
      String(parsed["error"] ?? "Apps Script returned an unspecified error."),
    );
  }

  return { ok: true, data: parsed["data"] };
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? serviceRoleKey;

    const authHeader = req.headers.get("Authorization") ?? "";
    if (!authHeader.startsWith("Bearer ")) {
      return jsonResponse({ ok: false, error: "Missing authorization token." }, 401);
    }
    const token = authHeader.slice(7).trim();

    const supabaseUser = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const {
      data: { user },
      error: authErr,
    } = await supabaseUser.auth.getUser(token);

    if (authErr || !user) {
      return jsonResponse({ ok: false, error: "Invalid or expired user session." }, 401);
    }

    const supabaseAdmin = createClient(supabaseUrl, serviceRoleKey);
    const { data: profile, error: profErr } = await supabaseAdmin
      .from("profiles")
      .select("role, permissions")
      .eq("id", user.id)
      .single();

    if (profErr || !profile) {
      return jsonResponse({ ok: false, error: "User profile not found." }, 403);
    }

    const role = String(profile.role ?? "user");
    const permissions = profile.permissions as Record<string, unknown> | null;

    let body: Record<string, unknown> = {};
    if (req.method === "POST") {
      try {
        body = (await req.json()) as Record<string, unknown>;
      } catch {
        body = {};
      }
    }

    const url = new URL(req.url);
    const action = String(
      body["action"] ?? url.searchParams.get("action") ?? "dashboard",
    ).trim();
    const payload = (body["payload"] ?? {}) as Record<string, unknown>;

    if (action === "getConfig") {
      if (!hasTabPermission(role, permissions, "view")) {
        return jsonResponse({ ok: false, error: "Forbidden." }, 403);
      }
      const webappUrl = await resolveWebAppUrl(supabaseAdmin);
      return jsonResponse({
        ok: true,
        data: {
          configured: Boolean(webappUrl),
          spreadsheetId: SPREADSHEET_ID,
          spreadsheetName: SPREADSHEET_NAME,
          spreadsheetUrl: SPREADSHEET_URL,
          isAdmin: role === "admin",
        },
      });
    }

    if (action === "setConfig") {
      if (role !== "admin") {
        return jsonResponse(
          { ok: false, error: "Only administrators can configure the Google Sheet connection." },
          403,
        );
      }
      const nextUrl = String(payload["webappUrl"] ?? "").trim();
      if (!isValidAppsScriptUrl(nextUrl)) {
        return jsonResponse({
          ok: false,
          error:
            "Enter a valid Google Apps Script Web App URL (https://script.google.com/macros/s/.../exec).",
        });
      }

      const pingResult = await callAppsScript(nextUrl, "GET", "ping");

      const { error: upsertErr } = await supabaseAdmin
        .from("app_integrations")
        .upsert({
          key: "maintenance_gsheet",
          config: {
            webapp_url: nextUrl,
            spreadsheet_id: SPREADSHEET_ID,
            spreadsheet_name: SPREADSHEET_NAME,
          },
          updated_by: user.id,
          updated_at: new Date().toISOString(),
        });

      if (upsertErr) {
        return jsonResponse({
          ok: false,
          error: `Verified Web App, but failed saving config to Supabase: ${upsertErr.message}`,
        });
      }

      return jsonResponse({
        ok: true,
        data: {
          configured: true,
          ping: pingResult.data,
          spreadsheetId: SPREADSHEET_ID,
          spreadsheetName: SPREADSHEET_NAME,
          spreadsheetUrl: SPREADSHEET_URL,
        },
      });
    }

    if (action === "dashboard") {
      if (!hasTabPermission(role, permissions, "view")) {
        return jsonResponse(
          { ok: false, error: "You do not have view permission for My Division." },
          403,
        );
      }
      const webappUrl = await resolveWebAppUrl(supabaseAdmin);
      if (!webappUrl) {
        return jsonResponse({
          ok: false,
          needsSetup: true,
          spreadsheetId: SPREADSHEET_ID,
          spreadsheetName: SPREADSHEET_NAME,
          spreadsheetUrl: SPREADSHEET_URL,
          error:
            "Google Sheet Apps Script Web App is not connected yet. Deploy D:\\Maintenance\\apps_script\\Code.gs as a Web App and paste the /exec URL.",
        });
      }
      const result = await callAppsScript(webappUrl, "GET", "dashboard");
      return jsonResponse(result);
    }

    if (action === "addComplaint" || action === "updateComplaint") {
      if (!hasTabPermission(role, permissions, "edit")) {
        return jsonResponse(
          { ok: false, error: "You do not have edit permission for My Division." },
          403,
        );
      }
      const webappUrl = await resolveWebAppUrl(supabaseAdmin);
      if (!webappUrl) {
        return jsonResponse({
          ok: false,
          needsSetup: true,
          error: "Google Sheet Apps Script Web App is not connected yet.",
        });
      }
      const result = await callAppsScript(webappUrl, "POST", action, payload);
      return jsonResponse(result);
    }

    if (action === "deleteComplaint") {
      if (!hasTabPermission(role, permissions, "delete")) {
        return jsonResponse(
          { ok: false, error: "You do not have delete permission for My Division." },
          403,
        );
      }
      const webappUrl = await resolveWebAppUrl(supabaseAdmin);
      if (!webappUrl) {
        return jsonResponse({
          ok: false,
          needsSetup: true,
          error: "Google Sheet Apps Script Web App is not connected yet.",
        });
      }
      const result = await callAppsScript(webappUrl, "POST", "deleteComplaint", payload);
      return jsonResponse(result);
    }

    return jsonResponse({ ok: false, error: `Unknown action: ${action}` }, 400);
  } catch (err) {
    const msg = err instanceof Error ? err.message : String(err);
    return jsonResponse({ ok: false, error: msg });
  }
});
