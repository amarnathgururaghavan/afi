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

function normalizeStringList(raw: unknown): string[] {
  if (!Array.isArray(raw)) return [];
  const seen = new Set<string>();
  const out: string[] = [];
  for (const item of raw) {
    const clean = String(item ?? "").trim();
    const key = clean.toLowerCase();
    if (clean && !seen.has(key)) {
      seen.add(key);
      out.push(clean);
    }
  }
  return out;
}

/**
 * Only Admin or Division Leads (whose `allowed_divisions` contains `division`)
 * may add, edit, or delete complaints. Zonal Heads assigned only via
 * `allowed_division_sites` have strictly READ-ONLY (view) access.
 */
function canMutateDivision(
  role: string,
  allowedDivisions: string[],
  division: string,
): boolean {
  if (role === "admin") return true;
  const divTarget = String(division ?? "").trim();
  return divTarget.length > 0 && allowedDivisions.includes(divTarget);
}

function filterSnapshotByScope(
  rawData: unknown,
  role: string,
  allowedDivisions: string[],
  allowedSites: string[],
): unknown {
  if (role === "admin" || !rawData || typeof rawData !== "object") {
    return rawData;
  }
  const data = rawData as Record<string, unknown>;
  const allowedDivSet = new Set(allowedDivisions);
  const allowedSiteSet = new Set(
    allowedSites.map((s) => s.trim().toLowerCase()).filter(Boolean),
  );

  const asArr = (v: unknown): Array<Record<string, unknown>> =>
    Array.isArray(v)
      ? v.filter((x): x is Record<string, unknown> =>
          Boolean(x) && typeof x === "object"
        )
      : [];

  const matchesSiteOrDiv = (division: unknown, site: unknown): boolean => {
    const d = String(division ?? "").trim();
    const s = String(site ?? "").trim().toLowerCase();
    return (d.length > 0 && allowedDivSet.has(d)) ||
      (s.length > 0 && allowedSiteSet.has(s));
  };

  const sites = asArr(data["sites"]).filter((s) =>
    matchesSiteOrDiv(s["division"], s["site"])
  );

  const effectiveDivisions = new Set<string>(allowedDivisions);
  const allowedRegions = new Set<string>();
  for (const s of sites) {
    const d = String(s["division"] ?? "").trim();
    const r = String(s["region"] ?? "").trim();
    if (d) effectiveDivisions.add(d);
    if (r) allowedRegions.add(r);
  }

  const divisions = asArr(data["divisions"]).filter((d) =>
    effectiveDivisions.has(String(d["division"] ?? "").trim())
  );
  for (const d of divisions) {
    const r = String(d["region"] ?? "").trim();
    if (r) allowedRegions.add(r);
  }

  const regions = asArr(data["regions"]).filter((r) =>
    allowedRegions.has(String(r["region"] ?? "").trim())
  );
  const kaRotation = asArr(data["kaRotation"]).filter((k) =>
    effectiveDivisions.has(String(k["division"] ?? "").trim())
  );
  const complaints = asArr(data["complaints"]).filter((c) =>
    matchesSiteOrDiv(c["division"], c["site"])
  );
  const divisionLeads = asArr(data["divisionLeads"]).filter((l) =>
    effectiveDivisions.has(String(l["division"] ?? "").trim())
  );
  const siteContactMatrix = asArr(data["siteContactMatrix"]).filter((m) =>
    matchesSiteOrDiv(m["division"], m["trackerSite"])
  );

  const rawDropdowns =
    data["dropdowns"] && typeof data["dropdowns"] === "object"
      ? (data["dropdowns"] as Record<string, unknown>)
      : {};
  const dropdowns: Record<string, unknown> = {
    ...rawDropdowns,
    divisions: Array.from(effectiveDivisions),
    regions: Array.from(allowedRegions),
  };

  const hasDivision8 = effectiveDivisions.has("Division 8");

  return {
    ...data,
    tgNote: hasDivision8 ? data["tgNote"] ?? "" : "",
    sites,
    dropdowns,
    regions,
    divisions,
    kaRotation,
    divisionLeads,
    siteContactMatrix,
    complaints,
  };
}

function findSiteDivision(
  dashboardData: unknown,
  siteName: string,
): string | null {
  if (!dashboardData || typeof dashboardData !== "object") return null;
  const target = siteName.trim().toLowerCase();
  if (!target) return null;
  const sites = (dashboardData as Record<string, unknown>)["sites"];
  if (!Array.isArray(sites)) return null;
  for (const item of sites) {
    if (!item || typeof item !== "object") continue;
    const row = item as Record<string, unknown>;
    if (String(row["site"] ?? "").trim().toLowerCase() === target) {
      return String(row["division"] ?? "").trim();
    }
  }
  return null;
}

function findComplaintMeta(
  dashboardData: unknown,
  complaintId: string,
  rowNum?: number,
): { division: string; site: string } | null {
  if (!dashboardData || typeof dashboardData !== "object") return null;
  const list = (dashboardData as Record<string, unknown>)["complaints"];
  if (!Array.isArray(list)) return null;
  const idTarget = complaintId.trim().toLowerCase();
  for (const item of list) {
    if (!item || typeof item !== "object") continue;
    const c = item as Record<string, unknown>;
    const cId = String(c["id"] ?? "").trim().toLowerCase();
    const cRow = Number(c["row"] ?? 0);
    if ((idTarget && cId === idTarget) || (rowNum && rowNum > 0 && cRow === rowNum)) {
      return {
        division: String(c["division"] ?? "").trim(),
        site: String(c["site"] ?? "").trim(),
      };
    }
  }
  return null;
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
      .select("role, permissions, allowed_divisions, allowed_division_sites")
      .eq("id", user.id)
      .single();

    if (profErr || !profile) {
      return jsonResponse({ ok: false, error: "User profile not found." }, 403);
    }

    const role = String(profile.role ?? "user");
    const permissions = profile.permissions as Record<string, unknown> | null;
    const allowedDivisions = normalizeStringList(
      (profile as Record<string, unknown>)["allowed_divisions"],
    );
    const allowedSites = normalizeStringList(
      (profile as Record<string, unknown>)["allowed_division_sites"],
    );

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
      return jsonResponse({
        ok: true,
        data: filterSnapshotByScope(
          result.data,
          role,
          allowedDivisions,
          allowedSites,
        ),
      });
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

      if (role !== "admin") {
        if (allowedDivisions.length === 0) {
          return jsonResponse(
            {
              ok: false,
              error:
                "Assigned zonal sites are view-only. Only the division lead or admin can add or edit complaints.",
            },
            403,
          );
        }
        const snapshot = await callAppsScript(webappUrl, "GET", "dashboard");
        if (action === "addComplaint") {
          const siteName = String(payload["site"] ?? "").trim();
          const targetDivision = findSiteDivision(snapshot.data, siteName);
          if (!targetDivision || !canMutateDivision(role, allowedDivisions, targetDivision)) {
            return jsonResponse(
              {
                ok: false,
                error:
                  "Assigned zonal sites are view-only. Only the division lead or admin can add complaints in this division.",
              },
              403,
            );
          }
        } else {
          const complaintId = String(payload["id"] ?? "").trim();
          const rowNum = payload["row"] !== undefined ? Number(payload["row"]) : undefined;
          const existingMeta = findComplaintMeta(snapshot.data, complaintId, rowNum);
          if (!existingMeta || !canMutateDivision(role, allowedDivisions, existingMeta.division)) {
            return jsonResponse(
              {
                ok: false,
                error:
                  "Assigned zonal sites are view-only. Only the division lead or admin can edit complaints in this division.",
              },
              403,
            );
          }
          if (payload["site"] !== undefined) {
            const nextSite = String(payload["site"] ?? "").trim();
            if (nextSite) {
              const nextDivision = findSiteDivision(snapshot.data, nextSite);
              if (!nextDivision || !canMutateDivision(role, allowedDivisions, nextDivision)) {
                return jsonResponse(
                  {
                    ok: false,
                    error: "You cannot move a complaint outside your assigned division(s).",
                  },
                  403,
                );
              }
            }
          }
        }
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

      if (role !== "admin") {
        if (allowedDivisions.length === 0) {
          return jsonResponse(
            {
              ok: false,
              error:
                "Assigned zonal sites are view-only. Only the division lead or admin can delete complaints.",
            },
            403,
          );
        }
        const snapshot = await callAppsScript(webappUrl, "GET", "dashboard");
        const complaintId = String(payload["id"] ?? "").trim();
        const rowNum = payload["row"] !== undefined ? Number(payload["row"]) : undefined;
        const existingMeta = findComplaintMeta(snapshot.data, complaintId, rowNum);
        if (!existingMeta || !canMutateDivision(role, allowedDivisions, existingMeta.division)) {
          return jsonResponse(
            {
              ok: false,
              error:
                "Assigned zonal sites are view-only. Only the division lead or admin can delete complaints in this division.",
            },
            403,
          );
        }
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
