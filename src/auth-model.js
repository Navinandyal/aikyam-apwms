export function validateNewPassword(password,confirmation){
 if(typeof password!=='string'||password.length<12||password.length>128)throw Error('Use 12–128 characters for your new password.');
 if(password!==confirmation)throw Error('Passwords do not match.');
 return true;
}
export function inviteStatus(i,now=Date.now()){
 if(i.accepted_at)return 'Accepted';if(i.revoked_at)return 'Revoked';if(new Date(i.expires_at).getTime()<=now)return 'Expired';
 if(i.delivery_status==='failed')return 'Delivery failed';if(i.delivery_status==='sent')return 'Sent · awaiting acceptance';if(i.delivery_status==='sending')return 'Sending';return 'Not sent';
}
export const inviteAuthType=t=>['invite','magiclink'].includes(t)?t:null;
export function readInviteLink(href){const u=new URL(href);return {token:u.searchParams.get('invite')||'',hash:u.searchParams.get('auth_token')||'',type:inviteAuthType(u.searchParams.get('auth_type'))};}
export function cleanInviteAuthLink(href){const u=new URL(href);u.searchParams.delete('auth_token');u.searchParams.delete('auth_type');return u.toString();}

// Always use an explicit, clean application root; never retain a previous localhost or route.
export function passwordResetRedirect(href){
 const u=new URL(href);
 if(u.protocol!=='https:'&&!(u.protocol==='http:'&&['localhost','127.0.0.1','[::1]'].includes(u.hostname)))throw Error('Open APWMS using its secure HTTPS address to reset your password.');
 return new URL('/',u.origin).toString();
}
export function recoveryToken(href){const p=new URL(href).searchParams;return p.get('type')==='recovery'&&p.get('token_hash')?p.get('token_hash'):'';}
export function cleanRecoveryLink(href){const u=new URL(href);u.searchParams.delete('token_hash');u.searchParams.delete('type');return u.toString();}
