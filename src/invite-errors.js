// Never retry an invitation automatically: the provider may already have accepted it.
export async function describeInviteError(error){
 const status=error?.context?.status;let detail;
 try{detail=await error?.context?.json?.()}catch{}
 if(detail?.error)return String(detail.error);
 if(status===404)return 'Invitation API is unavailable. Start the APWMS Node server (not static hosting), then check invitation history before resending.';
 if(status===401||status===403)return 'Invitation service rejected access. Check your signed-in role, session and allowed application origin.';
 if(status===503)return 'Invitation email service is not configured. Check server environment variables for the selected email provider and Supabase service credentials.';
 if(error?.name==='FunctionsFetchError'||error?.name==='FunctionsRelayError'||/failed to send a request/i.test(error?.message||''))return 'Cannot reach the invitation service. Start the APWMS Node/Vite server and verify the network and browser origin. Check invitation history before trying again.';
 return error?.message||'Invitation could not be completed. Check invitation history before retrying.';
}
