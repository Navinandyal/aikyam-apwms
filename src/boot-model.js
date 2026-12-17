// A successful response for this exact user and organization is required before showing content.
export function bootStage({session,uid,orgLoadedFor,orgId,workspaceLoadedFor,member}){
 if(session===undefined)return 'session';if(!session)return 'login';
 if(orgLoadedFor!==uid)return 'organizations';if(!orgId)return 'initialize';
 if(workspaceLoadedFor!==`${uid}:${orgId}`)return 'workspace';
 return member?.active?'ready':'inactive';
}
export const retryDelay=attempt=>Math.min(15000,1000*2**Math.min(attempt,4));
