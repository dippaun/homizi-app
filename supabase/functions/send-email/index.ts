import { adminClient, env, json, secretsEqual } from "../_shared/http.ts";

// Email for the notices that matter (a like on your home, a lead waiting
// 24 hours, a match, a visit request or answer, someone liked you).
// Called by the notifications_send_email trigger with only a notification
// id. The words come from public.push_payload, the same short copy as push:
// no phone number, no message text, at most a first name.
// Needs RESEND_API_KEY and EMAIL_FROM; without them nothing is sent.

type Copy = {
  send?: boolean;
  user_id?: string;
  title?: string;
  body?: string;
  link?: string;
};

const escape = (text: string) =>
  text.replace(/[&<>"']/g, (c) =>
    ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!
  );

export function emailHtml(title: string, body: string, href: string): string {
  return `<!doctype html><html><body style="margin:0;background:#FAF8F6;font-family:Inter,Arial,sans-serif;color:#172033">
<table width="100%" cellpadding="0" cellspacing="0"><tr><td align="center" style="padding:32px 16px">
<table width="100%" style="max-width:480px;background:#FFFFFF;border-radius:20px;padding:28px">
<tr><td style="font-weight:800;font-size:20px;color:#F75620">HOMIZI</td></tr>
<tr><td style="padding-top:18px;font-weight:800;font-size:22px;line-height:1.25">${escape(title)}</td></tr>
<tr><td style="padding-top:8px;font-size:15px;line-height:1.5;color:#5B6475">${escape(body)}</td></tr>
<tr><td style="padding-top:22px"><a href="${escape(href)}" style="display:inline-block;background:#D63E12;color:#FFFFFF;text-decoration:none;font-weight:700;padding:14px 22px;border-radius:14px">Open HOMIZI</a></td></tr>
<tr><td style="padding-top:22px;font-size:12px;color:#8A90A0">You get this because email alerts are on in HOMIZI. Turn them off in Settings → Notifications.</td></tr>
</table></td></tr></table></body></html>`;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return json({ ok: false, error: "method" }, 405);
  }
  const secret = env("EMAIL_WEBHOOK_SECRET");
  const header = req.headers.get("x-homizi-email-secret") ?? "";
  if (!secretsEqual(secret, header)) {
    return json({ ok: false, error: "unauthorized" }, 401);
  }
  const apiKey = env("RESEND_API_KEY");
  const from = env("EMAIL_FROM");
  if (!apiKey || !from) {
    return json({ ok: true, sent: false, reason: "unconfigured" });
  }
  const payload = await req.json().catch(() => ({}));
  const notificationId = String(payload.notification_id ?? "");
  if (!notificationId) {
    return json({ ok: true, sent: false, reason: "ignored" });
  }
  const admin = adminClient();
  const { data: copyRaw, error } = await admin.rpc("push_payload", {
    p_notification_id: notificationId,
  });
  const copy = (copyRaw ?? {}) as Copy;
  if (error || copy.send !== true || !copy.user_id || !copy.title) {
    return json({ ok: true, sent: false, reason: "ignored" });
  }
  const { data: user } = await admin.auth.admin.getUserById(copy.user_id);
  const to = user?.user?.email ?? "";
  if (!to || !to.includes("@")) {
    return json({ ok: true, sent: false, reason: "no_email" });
  }
  const base = env("PUSH_APP_URL") || "https://dippaun.github.io/homizi-app";
  const href = base.replace(/\/$/, "") + "/#" + (copy.link ?? "/notifications");
  const response = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${apiKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      from,
      to: [to],
      subject: copy.title,
      html: emailHtml(copy.title, copy.body ?? "", href),
      text: `${copy.title}\n\n${copy.body ?? ""}\n\n${href}`,
    }),
  });
  return json({ ok: true, sent: response.ok });
});
