import {AccessToken,RoomServiceClient,TrackSource} from 'livekit-server-sdk'
export async function jeton(id,role,differe=false){const t=new AccessToken('devkey','secretsecretsecretsecretsecretsecret',{identity:id,ttl:3600,metadata:JSON.stringify(role==='student'?{role,pub:{micro:true,camera:true}}:{role})});t.addGrant({room:'banc',roomJoin:true,canPublish:!differe,canPublishSources:differe?[]:[TrackSource.MICROPHONE,TrackSource.CAMERA],canSubscribe:true,canPublishData:true});return t.toJwt()}

const api=new RoomServiceClient('http://127.0.0.1:7890','devkey','secretsecretsecretsecretsecretsecret')
export const meta=m=>api.updateRoomMetadata('banc',JSON.stringify(m)).catch(e=>'meta '+e.message)
export async function webhook(type,dire){ // ce que livekit-webhook fait a chaque entree et sortie
 const ps=await api.listParticipants('banc');const la=ps.some(p=>p.identity==='maitre')
 if(la)for(const p of ps){const m=JSON.parse(p.metadata||'{}');if(m.role==='student'&&!p.permission.canPublish){await api.updateParticipant('banc',p.identity,{permission:{canSubscribe:true,canPublishData:p.permission.canPublishData,hidden:false,canUpdateMetadata:false,canPublish:true,canPublishSources:[TrackSource.MICROPHONE,TrackSource.CAMERA]}});dire('S droits rendus a '+p.identity)}}
 await meta(la?{}:{sans_enseignant:{depuis:Date.now()}});dire('S marque '+(la?'levee':'posee'))}
