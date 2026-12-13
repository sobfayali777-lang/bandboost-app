import { serve } from "https://deno.land/std@0.224.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405, headers: corsHeaders });

  const apiKey = Deno.env.get("GEMINI_API_KEY");
  if (!apiKey) return Response.json({ error: "AI service is not configured." }, { status: 500, headers: corsHeaders });

  const authHeader = req.headers.get("Authorization");
  if (!authHeader) return Response.json({ error: "Sign-in required." }, { status: 401, headers: corsHeaders });

  try {
    const payload = await req.json();
    const upstream = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/gemini-3-flash-preview:generateContent?key=${apiKey}`,
      { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(payload) },
    );
    const data = await upstream.json();
    return Response.json(data, { status: upstream.status, headers: corsHeaders });
  } catch (_error) {
    return Response.json({ error: "AI request failed." }, { status: 500, headers: corsHeaders });
  }
});
