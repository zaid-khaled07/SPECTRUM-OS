import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed." }, 405);

  try {
    const body = await req.json();
    const accessCode = typeof body?.accessCode === "string" ? body.accessCode.trim().toUpperCase().replace(/\s+/g, " ") : "";
    const password = typeof body?.password === "string" ? body.password : "";

    if (!accessCode || password.length < 8) {
      return json({ error: "Enter your full access code and password." }, 400);
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");

    if (!supabaseUrl || !serviceRoleKey || !anonKey) {
      console.error("login-account configuration missing", {
        hasUrl: Boolean(supabaseUrl),
        hasServiceRoleKey: Boolean(serviceRoleKey),
        hasAnonKey: Boolean(anonKey),
      });
      return json({ error: "Login service is not fully configured. Contact the administrator." }, 500);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });
    const auth = createClient(supabaseUrl, anonKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const { data: profile, error: profileError } = await admin
      .from("profiles")
      .select("auth_email")
      .eq("access_code", accessCode)
      .maybeSingle();

    if (profileError) {
      console.error("login-account profile lookup failed", profileError.message);
      return json({ error: "Unable to verify the access code right now. Contact the administrator." }, 500);
    }

    if (!profile?.auth_email) {
      return json({ error: "Invalid access code or password." }, 401);
    }

    const { data, error: authError } = await auth.auth.signInWithPassword({
      email: profile.auth_email,
      password,
    });

    if (authError || !data.session) {
      console.warn("login-account password authentication rejected", {
        status: authError?.status,
        code: authError?.code,
        message: authError?.message,
      });
      return json({ error: "Invalid access code or password. Check the full access code and password, then try again." }, 401);
    }

    return json({ session: data.session });
  } catch (error) {
    console.error("login-account unexpected error", error instanceof Error ? error.message : String(error));
    return json({ error: "Login request could not be processed. Please try again." }, 400);
  }
});
