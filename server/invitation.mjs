import {missingInviteConfig,sendInviteMail,inviteMailFailure} from './mail-provider.mjs';
// Service credentials and mail API key exist only in the server environment.
const roleLabels = { AD: 'Organization Administrator', HR: 'HR Manager', PM: 'Project Manager', SM: 'Scrum Master', TL: 'Team Lead', DEV: 'Developer', QAL: 'QA Lead', QAE: 'QA Engineer', UX: 'UI/UX Designer', EMP: 'Employee', GST: 'Guest / Client', AUD: 'Auditor' };
const escapeHtml = (s) => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
export function invitationHandler(env, dependencies = {}) {
    const get = (k) => env[k];
    return async (req) => {
        const app = get('APWMS_APP_URL') || '';
        const origin = req.headers.get('origin');
        // Preflight is independent of mail configuration. Reflect the requesting origin only on
        // non-credentialed responses; application POSTs still require exact allow-list + JWT.
        const cors = { 'Access-Control-Allow-Origin': origin || '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type, x-supabase-api-version, traceparent, tracestate, baggage, x-retry-count, prefer', 'Access-Control-Allow-Methods': 'POST, OPTIONS', 'Vary': 'Origin', 'Cache-Control': 'no-store' };
        const reply = (status, body) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
        if (req.method === 'OPTIONS')
            return new Response(null, { status: 204, headers: cors });
        if (req.method !== 'POST')
            return reply(405, { error: 'Method not allowed' });
        let base;
        try {
            base = new URL(app);
            if (!['https:', 'http:'].includes(base.protocol) || base.protocol === 'http:' && !['localhost', '127.0.0.1'].includes(base.hostname) || base.username || base.password)
                throw Error();
        }
        catch {
            return reply(503, { error: 'Set APWMS_APP_URL to the actual application URL in server environment variables.' });
        }
        const allowed = new Set([base.origin]);
        for (const entry of (get('APWMS_ALLOWED_ORIGINS') || '').split(',')) {
            try {
                const u = new URL(entry.trim());
                if (u.protocol === 'https:' || u.protocol === 'http:' && ['localhost', '127.0.0.1'].includes(u.hostname))
                    allowed.add(u.origin);
            }
            catch { /* ignore invalid entries */ }
        }
        if (origin && !allowed.has(origin))
            return reply(403, { error: 'This application URL is not authorized for invitations. Ask your administrator to add this exact HTTPS origin in Render APWMS_ALLOWED_ORIGINS (or set APWMS_APP_URL to your custom domain).' });
        try {
            const auth = req.headers.get('authorization') || '';
            if (!auth.startsWith('Bearer '))
                return reply(401, { error: 'Sign in first' });
            const url = get('SUPABASE_URL'), anon = get('SUPABASE_ANON_KEY'), service = get('SUPABASE_SERVICE_ROLE_KEY');
            const configurationError = missingInviteConfig(env);
            if (configurationError) return reply(503, { error: configurationError });
            const createClient = dependencies.createClient || (await import('@supabase/supabase-js')).createClient;
            const caller = createClient(url, anon, { global: { headers: { Authorization: auth } }, auth: { persistSession: false, autoRefreshToken: false } });
            const { data: identity, error: authError } = await caller.auth.getUser(auth.slice(7));
            if (authError || !identity.user)
                return reply(401, { error: 'Sign in again' });
            let body;
            try {
                body = await req.json();
            }
            catch {
                return reply(400, { error: 'Invalid request' });
            }
            if (!body || typeof body !== 'object')
                return reply(400, { error: 'Invalid request' });
            const { o, e, n, c, d } = body;
            if (typeof o !== 'string' || typeof e !== 'string' || typeof n !== 'string' || typeof c !== 'string' || !Object.hasOwn(roleLabels, c) || !d || typeof d !== 'object' || Array.isArray(d) || e.length > 254 || n.trim().length < 1 || n.length > 150)
                return reply(400, { error: 'Invalid invitation details' });
            // Caller-scoped RPC checks actor role, tenant, target role, employee uniqueness and rate limits.
            const created = await caller.rpc('org_invite', { o, e: e.trim().toLowerCase(), n: n.trim(), c, d: { department: d.department || null, designation: d.designation || null } });
            if (created.error)
                return reply(400, { error: created.error.message });
            const admin = createClient(url, service, { auth: { persistSession: false, autoRefreshToken: false } });
            const context = await admin.rpc('org_invite_mail_context', { t: created.data });
            if (context.error || !context.data)
                return reply(502, { error: 'Invitation recorded, but email preparation failed. Refresh invitation history.' });
            const inv = context.data;
            let delivered = false;
            try {
                const type = inv.existing ? 'magiclink' : 'invite';
                const generated = await admin.auth.admin.generateLink({ type, email: inv.email, options: { redirectTo: base.toString(), ...(type === 'invite' ? { data: { display_name: inv.name } } : {}) } });
                if (generated.error || !generated.data?.properties?.hashed_token)
                    throw Error('Auth invitation link could not be generated');
                const link = new URL(base);
                link.search = '';
                link.hash = '';
                link.searchParams.set('invite', created.data);
                link.searchParams.set('auth_token', generated.data.properties.hashed_token);
                link.searchParams.set('auth_type', type);
                const name = escapeHtml(inv.name), company = escapeHtml(inv.company), role = escapeHtml(roleLabels[inv.role_code]), href = escapeHtml(link.toString());
                const html = `<div style="background:#f4f5fb;padding:24px;font-family:Arial,sans-serif;color:#25304a"><div style="max-width:580px;background:white;margin:auto;border:1px solid #e4e7f0;border-radius:14px;padding:32px"><p style="font-size:12px;color:#5546d9;font-weight:bold;letter-spacing:2px">AIKYAM · APWMS</p><h1 style="font-size:25px;color:#24294b">Welcome to ${company}!</h1><p>Dear ${name},</p><p>Greetings from ${company}! We are delighted to invite you to join our APWMS workspace.</p><p>Your assigned role is <strong>${role}</strong>. You will be able to collaborate with your team and access the tools appropriate to your responsibilities.</p><p>${inv.requires_password ? 'Accept your invitation, verify your email and create your own secure password to get started.' : 'Accept your invitation to connect your existing account to the workspace.'}</p><p style="margin:28px 0"><a href="${href}" style="display:inline-block;background:#5546d9;color:white;text-decoration:none;padding:14px 24px;border-radius:8px;font-weight:bold">Accept invitation</a></p><p style="font-size:13px;color:#596680">This personal, single-use invitation expires within 48 hours (the authentication link may expire sooner). Do not forward it. If you were not expecting this invitation, ignore this email or contact your administrator.</p><p>Warm regards,<br><strong>${company}</strong><br>People &amp; Operations Team</p></div></div>`;
                const text = `Dear ${inv.name},\n\nGreetings from ${inv.company}! Welcome to our APWMS workspace. Your assigned role is ${roleLabels[inv.role_code]}. ${inv.requires_password ? 'Verify your email and create your own password.' : 'Accept the invitation to join with your existing account.'}\n\nAccept invitation: ${link}\n\nDo not forward this single-use link. It expires within 48 hours; the authentication link may expire sooner.\n\nWarm regards,\n${inv.company}\nPeople & Operations Team`;
                const sent = await sendInviteMail(env, { invitationId: inv.id, to: inv.email, subject: `Welcome to ${String(inv.company).replace(/[\r\n]/g, ' ')} — APWMS invitation`, html, text }, dependencies);
                delivered = true;
                const saved = await admin.rpc('org_invite_delivery', { i: inv.id, s: 'sent', m: sent.messageId || null });
                if (saved.error)
                    return reply(502, { error: 'Email was accepted by the provider, but its status could not be saved. Contact your administrator before resending.' });
                return reply(200, { status: 'sent', id: inv.id });
            }
            catch (e) {
                if (!delivered)
                    await admin.rpc('org_invite_delivery', { i: inv.id, s: 'failed', m: null });
                return reply(502, { error: delivered ? 'Email was accepted but status could not be confirmed. Check invitation history.' : 'Invitation saved, but email could not be sent. '+inviteMailFailure(env,e) });
            }
        }
        catch (e) {
            console.error('Invitation handler failed', e instanceof Error ? e.name : 'UnknownError');
            return reply(500, { error: 'Invitation service failed unexpectedly. Check function logs and invitation history before retrying.' });
        }
    };
}
