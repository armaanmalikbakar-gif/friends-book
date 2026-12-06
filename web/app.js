import { initializeApp } from "https://www.gstatic.com/firebasejs/11.10.0/firebase-app.js";
import { getAuth, onAuthStateChanged, createUserWithEmailAndPassword, signInWithEmailAndPassword, sendPasswordResetEmail, signOut, updateProfile } from "https://www.gstatic.com/firebasejs/11.10.0/firebase-auth.js";
import { getFirestore, collection, addDoc, query, orderBy, limit, onSnapshot, doc, getDoc, setDoc, serverTimestamp, runTransaction, getDocs, where, updateDoc, deleteDoc } from "https://www.gstatic.com/firebasejs/11.10.0/firebase-firestore.js";
import { getStorage, ref as storageRef, uploadBytes, getDownloadURL } from "https://www.gstatic.com/firebasejs/11.10.0/firebase-storage.js";
import { firebaseConfig } from "./firebase-config.js";

const $ = (id) => document.getElementById(id);
const authPanel = $("authPanel");
const composer = $("composerCard");
const feedEmpty = $("feedEmpty");
const feed = $("liveFeed");
const authForm = $("authForm");
let registerMode = false;
let stopFeed = null;
let stopStories = null;
let stopChat = null;
let activeConversationId = null;
let currentUser = null;
let auth = null;
let db = null;
let storage = null;
const profileCache = new Map();
let blockedUserIds = new Set();

function toast(message) {
  const old = document.querySelector(".toast"); if (old) old.remove();
  const el = document.createElement("div"); el.className = "toast"; el.textContent = message;
  document.body.append(el); setTimeout(() => el.remove(), 3000);
}
function showAuthError(message = "") { $("authError").textContent = message; }
function setSignedIn(user) {
  currentUser = user;
  authPanel.hidden = Boolean(user);
  composer.hidden = !user;
  $("profileEditor").hidden = !user;
  feedEmpty.hidden = Boolean(user);
  $("accountBtn").title = user ? "Sign out" : "Sign in";
  $("accountBtn").textContent = user ? "↪" : "◉";
  if (stopFeed) { stopFeed(); stopFeed = null; }
  feed.replaceChildren();
  if (user) { startFeed(); startStories(); loadFriendRequests(); loadProfileEditor(); } else { if(stopStories){stopStories();stopStories=null;} $("storiesPanel").hidden=true; $("friendRequestsPanel").hidden=true; if(stopChat){stopChat();stopChat=null;} activeConversationId=null; }
}
function formatDate(value) {
  if (!value?.toDate) return "Just now";
  return value.toDate().toLocaleString([], {dateStyle:"medium",timeStyle:"short"});
}
async function getProfile(uid) {
  if (profileCache.has(uid)) return profileCache.get(uid);
  const snap = await getDoc(doc(db,"users",uid));
  const data = snap.exists() ? snap.data() : {};
  profileCache.set(uid,data); return data;
}
async function loadBlockedUserIds() {
  if (!currentUser) return new Set();
  const snap=await getDocs(query(collection(db,"blocks"),where("blockerUid","==",currentUser.uid),limit(200)));
  blockedUserIds=new Set(snap.docs.map(item=>item.data().blockedUid).filter(Boolean));
  return blockedUserIds;
}
async function reportPost(post) {
  const reason=prompt("Why are you reporting this post? Please provide a short reason.");
  if(!reason || !reason.trim()) return;
  try { await addDoc(collection(db,"reports"),{reporterUid:currentUser.uid,reportedUid:post.authorId,targetType:"post",targetId:post.id,reason:reason.trim().slice(0,500),createdAt:serverTimestamp(),status:"open"}); toast("Report submitted. Thank you for helping keep Friends Book safe."); }
  catch(error) { console.error(error); toast("Could not submit report."); }
}
async function blockUser(uid,button,card) {
  if(!uid || uid===currentUser.uid || !confirm("Block this member? Their posts and stories will be hidden from your feed.")) return;
  if(button) button.disabled=true;
  try { await setDoc(doc(db,"blocks",currentUser.uid+"_"+uid),{blockerUid:currentUser.uid,blockedUid:uid,createdAt:serverTimestamp()}); blockedUserIds.add(uid); if(card)card.remove(); if(stopFeed)stopFeed(); startFeed(); startStories(); toast("Member blocked."); }
  catch(error) { console.error(error); if(button)button.disabled=false; toast("Could not block this member."); }
}
async function loadBlockedUsers() {
  const list=$("blockedUsersList"); list.textContent="Loading blocked members…";
  try {
    const snap=await getDocs(query(collection(db,"blocks"),where("blockerUid","==",currentUser.uid),limit(200)));
    blockedUserIds=new Set(snap.docs.map(item=>item.data().blockedUid).filter(Boolean)); list.replaceChildren();
    if(snap.empty){list.textContent="You have not blocked anyone.";return;}
    for(const item of snap.docs){
      const uid=item.data().blockedUid,profile=await getProfile(uid),row=document.createElement("div");
      row.style.cssText="display:flex;align-items:center;justify-content:space-between;gap:12px;padding:10px 0;border-top:1px solid #edf0f4";
      row.append(safeText("strong",profile.displayName||"Friends Book member"));
      const unblock=safeText("button","Unblock");unblock.type="button";
      unblock.addEventListener("click",async()=>{unblock.disabled=true;try{await deleteDoc(doc(db,"blocks",item.id));blockedUserIds.delete(uid);row.remove();if(!list.childElementCount)list.textContent="You have not blocked anyone.";if(stopFeed)stopFeed();startFeed();startStories();toast("Member unblocked.");}catch(error){console.error(error);unblock.disabled=false;toast("Could not unblock this member.");}});
      row.append(unblock);list.append(row);
    }
  } catch(error) { console.error(error); list.textContent="Blocked members could not load. Check Firestore rules."; }
}
function safeText(tag, value, className) {
  const el=document.createElement(tag); if(className) el.className=className; el.textContent=value ?? ""; return el;
}
function renderPost(post, profile, liked) {
  const card=document.createElement("article"); card.className="card post-card";
  const meta=document.createElement("div"); meta.className="post-meta";
  const avatar=profile.photoUrl ? document.createElement("img") : safeText("div",(profile.displayName||"F").slice(0,1).toUpperCase(),"avatar");
  if(profile.photoUrl){avatar.src=profile.photoUrl;avatar.alt=(profile.displayName||"Member")+" profile photo";avatar.className="avatar";avatar.style.objectFit="cover";}
  const identity=document.createElement("div");
  identity.append(safeText("strong",profile.displayName||"Friends Book member"),safeText("span",formatDate(post.createdAt),"muted"));
  meta.append(avatar,identity); card.append(meta);
  if(post.text) card.append(safeText("p",post.text,"post-body"));
  if(post.mediaUrl){const media=post.mediaType==="video"?document.createElement("video"):document.createElement("img");media.src=post.mediaUrl;media.alt="Post attachment";media.loading="lazy";media.style.cssText="max-width:100%;max-height:520px;object-fit:contain;border-radius:12px";if(post.mediaType==="video"){media.controls=true;media.preload="metadata";}card.append(media);}
  const actions=document.createElement("div"); actions.className="post-actions";
  const like=safeText("button",`${liked?"♥":"♡"} Like · ${post.likeCount||0}`);
  like.addEventListener("click",()=>toggleLike(post.id,liked,like));
  const commentButton=safeText("button","Comment");
  const shareButton=safeText("button","Share");
  shareButton.addEventListener("click",async()=>{
    const shareText=[profile.displayName||"Friends Book member",post.text||"",post.mediaUrl||""].filter(Boolean).join("\n");
    try{if(navigator.share)await navigator.share({title:"Friends Book post",text:shareText});else if(navigator.clipboard?.writeText){await navigator.clipboard.writeText(shareText);toast("Post details copied.");}else toast("Sharing is unavailable in this browser.");}catch(error){if(error.name!=="AbortError")toast("Could not share this post.");}
  });
  const saveButton=safeText("button","Save");
  saveButton.addEventListener("click",async()=>{
    if(!currentUser)return;
    saveButton.disabled=true;
    const savedRef=doc(db,"savedPosts",currentUser.uid+"_"+post.id);
    try{
      const saved=await getDoc(savedRef);
      if(saved.exists()){await import("https://www.gstatic.com/firebasejs/11.10.0/firebase-firestore.js").then(m=>m.deleteDoc(savedRef));saveButton.textContent="Save";toast("Removed from saved posts.");}
      else{await setDoc(savedRef,{uid:currentUser.uid,postId:post.id,savedAt:serverTimestamp()});saveButton.textContent="Saved";toast("Post saved.");}
    }catch(error){console.error(error);toast("Could not update saved posts.");}
    finally{saveButton.disabled=false;}
  });
  actions.append(like,commentButton,shareButton,saveButton);
  if(post.authorId!==currentUser.uid){
    const report=safeText("button","Report");report.addEventListener("click",()=>reportPost(post));
    const block=safeText("button","Block author");block.addEventListener("click",()=>blockUser(post.authorId,block,card));
    actions.append(report,block);
  }
  card.append(actions);
  const comments=document.createElement("div");comments.hidden=true;comments.style.cssText="border-top:1px solid #edf0f4;margin-top:10px;padding-top:10px";
  const commentList=document.createElement("div");commentList.style.cssText="display:grid;gap:8px;margin-bottom:10px";
  const form=document.createElement("form");form.style.cssText="display:flex;gap:8px";
  const input=document.createElement("input");input.placeholder="Write a comment…";input.maxLength=2000;input.required=true;input.style.cssText="min-width:0;flex:1;border:1px solid #e5eaf0;border-radius:9px;padding:10px";
  const send=safeText("button","Send","primary");send.type="submit";form.append(input,send);comments.append(commentList,form);card.append(comments);
  commentButton.addEventListener("click",async()=>{comments.hidden=!comments.hidden;if(!comments.hidden)await loadComments(post.id,commentList);});
  form.addEventListener("submit",async event=>{event.preventDefault();const value=input.value.trim();if(!value)return;send.disabled=true;try{await addDoc(collection(db,"posts",post.id,"comments"),{authorId:currentUser.uid,text:value,createdAt:serverTimestamp()});input.value="";await loadComments(post.id,commentList);}catch(error){console.error(error);toast("Comment could not be saved.");}finally{send.disabled=false;}});
  return card;
}
async function loadComments(postId,container){
 try{const snap=await getDocs(query(collection(db,"posts",postId,"comments"),orderBy("createdAt","asc"),limit(50)));container.replaceChildren();for(const item of snap.docs){const data=item.data(),profile=await getProfile(data.authorId);const row=document.createElement("div");row.style.cssText="background:#f5f7f9;border-radius:9px;padding:8px 10px";row.append(safeText("strong",profile.displayName||"Member"),safeText("span",": "+data.text));container.append(row);}if(snap.empty)container.append(safeText("span","No comments yet.","muted"));}catch(error){console.error(error);container.textContent="Comments could not load.";}
}
async function startFeed() {
  if(stopFeed){stopFeed();stopFeed=null;}
  try { await loadBlockedUserIds(); } catch(error) { console.error("Could not load block list",error); }
  const q=query(collection(db,"posts"),orderBy("createdAt","desc"),limit(50));
  stopFeed=onSnapshot(q,async snap=>{
    feed.replaceChildren();
    const visible=snap.docs.filter(item=>!blockedUserIds.has(item.data().authorId));
    if(!visible.length){feedEmpty.hidden=false;return;}
    feedEmpty.hidden=true;
    for(const item of visible){
      const post={id:item.id,...item.data()};
      try{
        const profile=await getProfile(post.authorId);
        const liked=Boolean((await getDoc(doc(db,"posts",post.id,"likes",currentUser.uid))).exists());
        feed.append(renderPost(post,profile,liked));
      }catch(error){console.error("Could not render post",error);}
    }
  },error=>{console.error(error);toast("Feed could not load. Check Firestore rules and indexes.");});
}

async function startStories(){
  try { await loadBlockedUserIds(); } catch(error) { console.error("Could not load block list",error); }
  const panel=$("storiesPanel"),list=$("storiesList");
  panel.hidden=false;
  if(stopStories)stopStories();
  stopStories=onSnapshot(query(collection(db,"stories"),orderBy("createdAt","desc"),limit(50)),async snap=>{
    list.replaceChildren();
    const now=Date.now();
    const active=snap.docs.filter(item=>{
      const expiry=item.data().expiresAt;
      return expiry?.toDate && expiry.toDate().getTime()>now && !blockedUserIds.has(item.data().authorId);
    });
    if(!active.length){list.textContent="No active stories yet. Share a photo to start.";return;}
    for(const item of active){
      const data=item.data(),profile=await getProfile(data.authorId);
      const card=document.createElement("div");
      card.style.cssText="min-width:120px;max-width:150px;flex:0 0 120px;border:1px solid #e5eaf0;border-radius:12px;overflow:hidden;background:#f5f7f9";
      const img=document.createElement("img");img.src=data.mediaUrl;img.alt="Story by "+(profile.displayName||"member");img.loading="lazy";img.style.cssText="width:100%;height:150px;object-fit:cover";
      const name=safeText("div",profile.displayName||"Member");name.style.cssText="padding:8px;font-weight:700;font-size:12px";
      card.append(img,name);list.append(card);
    }
  },error=>{console.error(error);list.textContent="Stories could not load. Check Firestore rules and indexes.";});
}

async function loadProfileEditor(){
  try{
    const profile=await getProfile(currentUser.uid);
    $("profileName").value=profile.displayName||currentUser.displayName||"";
    $("profileBio").value=profile.bio||"";
  }catch(error){console.error(error);toast("Profile could not be loaded.");}
}
async function loadFriendRequests(){
  const panel=$("friendRequestsPanel"),list=$("friendRequestsList");
  panel.hidden=false;list.textContent="Loading requests…";
  try{
    const requests=await getDocs(query(collection(db,"friendRequests"),where("toUid","==",currentUser.uid),where("status","==","pending"),limit(30)));
    list.replaceChildren();
    if(requests.empty){list.textContent="No pending friend requests.";return;}
    for(const item of requests.docs){
      const data=item.data(),profile=await getProfile(data.fromUid);
      const row=document.createElement("div");
      row.style.cssText="display:flex;align-items:center;justify-content:space-between;gap:12px;padding:12px 0;border-top:1px solid #edf0f4;flex-wrap:wrap";
      const name=safeText("strong",profile.displayName||"Friends Book member");
      const actions=document.createElement("div");actions.style.cssText="display:flex;gap:8px";
      const accept=safeText("button","Accept","primary");accept.type="button";
      const decline=safeText("button","Decline");decline.type="button";decline.style.cssText="border:1px solid #d8e0e8;background:white;color:#536276;padding:9px 14px;border-radius:10px";
      accept.addEventListener("click",()=>respondFriendRequest(item.id,"accepted",accept,decline));
      decline.addEventListener("click",()=>respondFriendRequest(item.id,"declined",accept,decline));
      actions.append(accept,decline);row.append(name,actions);list.append(row);
    }
  }catch(error){console.error(error);list.textContent="Friend requests could not load. Check Firestore rules.";}
}
async function openChat(friendUid,friendName){
 if(!currentUser || !friendUid || friendUid===currentUser.uid){toast("You cannot start a chat with your own account.");return;}
 try{
  const [blockedByMe,blockedMe]=await Promise.all([getDoc(doc(db,"blocks",currentUser.uid+"_"+friendUid)),getDoc(doc(db,"blocks",friendUid+"_"+currentUser.uid))]);
  if(blockedByMe.exists()||blockedMe.exists()){toast("Messaging is unavailable because one of you has blocked the other.");return;}
  const accepted=await Promise.all([
   getDocs(query(collection(db,"friendRequests"),where("fromUid","==",currentUser.uid),where("toUid","==",friendUid),where("status","==","accepted"),limit(1))),
   getDocs(query(collection(db,"friendRequests"),where("fromUid","==",friendUid),where("toUid","==",currentUser.uid),where("status","==","accepted"),limit(1)))
  ]);
  if(accepted.every(s=>s.empty)){toast("Messaging is available only after a friend request is accepted.");return;}
  const members=[currentUser.uid,friendUid].sort(),conversationId=members.join("_");
  const conversationRef=doc(db,"conversations",conversationId),conversation=await getDoc(conversationRef);
  if(!conversation.exists())await setDoc(conversationRef,{memberIds:members,createdAt:serverTimestamp(),updatedAt:serverTimestamp()});
  activeConversationId=conversationId;
  $("messagesPanel").hidden=false;$("chatWindow").hidden=false;$("messagesList").hidden=true;$("chatTitle").textContent="Chat with "+friendName;
  if(stopChat){stopChat();stopChat=null;}
  stopChat=onSnapshot(query(collection(db,"conversations",conversationId,"messages"),orderBy("createdAt","asc"),limit(100)),snapshot=>{
   const box=$("chatMessages");box.replaceChildren();
   for(const item of snapshot.docs){const data=item.data(),mine=data.authorId===currentUser.uid;const bubble=document.createElement("div");bubble.textContent=data.text;bubble.style.cssText="max-width:85%;justify-self:"+(mine?"end":"start")+";background:"+(mine?"#eaf0f6":"#f3f5f8")+";padding:9px 12px;border-radius:12px;white-space:pre-wrap";box.append(bubble);}
   box.scrollTop=box.scrollHeight;
  },error=>{console.error(error);toast("Messages could not load. Check Firestore rules.");});
 }catch(error){console.error(error);toast("Could not open this conversation.");}
}
async function loadSavedPosts(){
 const list=$("savedList");list.textContent="Loading saved posts…";
 try{
  const snap=await getDocs(query(collection(db,"savedPosts"),where("uid","==",currentUser.uid),limit(50)));
  const ids=snap.docs.map(item=>item.data().postId);list.replaceChildren();
  if(!ids.length){list.textContent="You have not saved any posts yet.";return;}
  for(const id of ids){const postSnap=await getDoc(doc(db,"posts",id));if(!postSnap.exists())continue;const post={id:postSnap.id,...postSnap.data()};const profile=await getProfile(post.authorId);const liked=(await getDoc(doc(db,"posts",id,"likes",currentUser.uid))).exists();list.append(renderPost(post,profile,liked));}
  if(!list.childElementCount)list.textContent="Saved posts are no longer available.";
 }catch(error){console.error(error);list.textContent="Saved posts could not load. Check Firestore rules.";}
}

async function loadVideos(){
 const list=$("videosList");list.textContent="Loading videos…";
 try{
  const snap=await getDocs(query(collection(db,"posts"),where("mediaType","==","video"),limit(50)));
  const items=snap.docs.filter(item=>!blockedUserIds.has(item.data().authorId)).sort((a,b)=>(b.data().createdAt?.seconds||0)-(a.data().createdAt?.seconds||0));
  list.replaceChildren();
  if(!items.length){list.textContent="No videos to show yet.";return;}
  for(const item of items){const post={id:item.id,...item.data()},profile=await getProfile(post.authorId),liked=(await getDoc(doc(db,"posts",item.id,"likes",currentUser.uid))).exists();list.append(renderPost(post,profile,liked));}
 }catch(error){console.error(error);list.textContent="Videos could not load. Check Firestore rules and indexes.";}
}
async function loadGroups(){
 const list=$("groupsList");list.textContent="Loading groups…";
 try{const snap=await getDocs(query(collection(db,"groups"),orderBy("createdAt","desc"),limit(50)));list.replaceChildren();if(snap.empty){list.textContent="No groups yet. Create the first community.";return;}for(const item of snap.docs){const d=item.data(),row=document.createElement("div");row.style.cssText="padding:12px 0;border-top:1px solid #edf0f4";row.append(safeText("strong",d.name||"Group"),safeText("p",d.description||"","muted"));const join=safeText("button","Join group","primary");join.type="button";join.addEventListener("click",async()=>{join.disabled=true;try{await setDoc(doc(db,"groupMembers",item.id+"_"+currentUser.uid),{groupId:item.id,uid:currentUser.uid,createdAt:serverTimestamp()});join.textContent="Joined";}catch(e){console.error(e);join.disabled=false;toast("Could not join group.");}});row.append(join);list.append(row);}}catch(e){console.error(e);list.textContent="Groups could not load. Check Firestore rules.";}
}
async function loadPages(){
 const list=$("pagesList");list.textContent="Loading pages…";
 try{const snap=await getDocs(query(collection(db,"pages"),orderBy("createdAt","desc"),limit(50)));list.replaceChildren();if(snap.empty){list.textContent="No pages yet. Create the first page.";return;}for(const item of snap.docs){const d=item.data(),row=document.createElement("div");row.style.cssText="padding:12px 0;border-top:1px solid #edf0f4";row.append(safeText("strong",d.name||"Page"),safeText("p",d.description||"","muted"));const follow=safeText("button","Follow","primary");follow.type="button";follow.addEventListener("click",async()=>{follow.disabled=true;try{await setDoc(doc(db,"pageFollows",item.id+"_"+currentUser.uid),{pageId:item.id,uid:currentUser.uid,createdAt:serverTimestamp()});follow.textContent="Following";}catch(e){console.error(e);follow.disabled=false;toast("Could not follow page.");}});row.append(follow);list.append(row);}}catch(e){console.error(e);list.textContent="Pages could not load. Check Firestore rules.";}
}
async function loadEvents(){
 const list=$("eventsList");list.textContent="Loading events…";
 try{const snap=await getDocs(query(collection(db,"events"),orderBy("eventDate","asc"),limit(50)));list.replaceChildren();if(snap.empty){list.textContent="No events yet. Create the first event.";return;}for(const item of snap.docs){const d=item.data(),row=document.createElement("div");row.style.cssText="padding:12px 0;border-top:1px solid #edf0f4";const date=d.eventDate?.toDate?d.eventDate.toDate().toLocaleString(): "Date to be confirmed";row.append(safeText("strong",d.title||"Event"),safeText("p",date+" · "+(d.location||"Online"),"muted"),safeText("p",d.details||"","muted"));const rsvp=safeText("button","I'm interested","primary");rsvp.type="button";rsvp.addEventListener("click",async()=>{rsvp.disabled=true;try{await setDoc(doc(db,"eventAttendees",item.id+"_"+currentUser.uid),{eventId:item.id,uid:currentUser.uid,createdAt:serverTimestamp()});rsvp.textContent="Interested";}catch(e){console.error(e);rsvp.disabled=false;toast("Could not save RSVP.");}});row.append(rsvp);list.append(row);}}catch(e){console.error(e);list.textContent="Events could not load. Check Firestore rules.";}
}

async function loadNotifications(){
 const list=$("notificationsList");list.textContent="Loading…";
 try{const snap=await getDocs(query(collection(db,"notifications"),where("recipientUid","==",currentUser.uid),limit(50)));const items=snap.docs.map(d=>({id:d.id,...d.data()})).sort((a,b)=>(b.createdAt?.seconds||0)-(a.createdAt?.seconds||0));list.replaceChildren();if(!items.length){list.textContent="No notifications yet.";return;}for(const item of items){const row=document.createElement("div");row.style.cssText="padding:12px 0;border-top:1px solid #edf0f4";row.append(safeText("strong",item.title||"Update"),safeText("div",item.body||"","muted"));list.append(row);if(!item.read){try{await updateDoc(doc(db,"notifications",item.id),{read:true});}catch(e){console.warn(e);}}}}
 catch(error){console.error(error);list.textContent="Notifications could not load. Check Firestore rules.";}
}
async function loadFriends(){
 const panel=$("friendsPanel"),list=$("friendsList");panel.hidden=false;list.textContent="Loading friends…";
 try{const [sent,received]=await Promise.all([getDocs(query(collection(db,"friendRequests"),where("fromUid","==",currentUser.uid),where("status","==","accepted"),limit(100))),getDocs(query(collection(db,"friendRequests"),where("toUid","==",currentUser.uid),where("status","==","accepted"),limit(100)))]);const ids=new Set();sent.docs.forEach(d=>{const uid=d.data().toUid;if(uid && uid!==currentUser.uid)ids.add(uid);});received.docs.forEach(d=>{const uid=d.data().fromUid;if(uid && uid!==currentUser.uid)ids.add(uid);});list.replaceChildren();if(!ids.size){list.textContent="No friends yet. Search for people to connect.";return;}for(const uid of ids){const p=await getProfile(uid);const row=document.createElement("div");row.style.cssText="padding:10px 0;border-top:1px solid #edf0f4";const name=safeText("strong",p.displayName||"Friends Book member");const message=safeText("button","Message");message.type="button";message.style.cssText="margin-left:12px;border:1px solid #d8e0e8;background:#fff;color:#183653;padding:7px 12px;border-radius:9px";message.addEventListener("click",()=>openChat(uid,p.displayName||"Friend"));row.append(name,message);list.append(row);}}catch(error){console.error(error);list.textContent="Friends could not load. Check Firestore rules and indexes.";}
}
async function respondFriendRequest(id,status,accept,decline){
  accept.disabled=true;decline.disabled=true;
  try{
    await updateDoc(doc(db,"friendRequests",id),{status});
    if(status==="accepted"){const req=await getDoc(doc(db,"friendRequests",id));const data=req.data();const members=[data.fromUid,data.toUid].sort(),friendshipRef=doc(db,"friendships",members.join("_")),existingFriendship=await getDoc(friendshipRef);if(!existingFriendship.exists())await setDoc(friendshipRef,{memberIds:members,requestId:id,createdAt:serverTimestamp()});await addDoc(collection(db,"notifications"),{actorUid:currentUser.uid,recipientUid:data.fromUid,requestId:id,title:"Friend request accepted",body:(currentUser.displayName||"A member")+" accepted your friend request.",type:"friend_accepted",read:false,createdAt:serverTimestamp()});}
    toast(status==="accepted"?"Friend request accepted.":"Friend request declined.");
    loadFriendRequests();
  }catch(error){console.error(error);accept.disabled=false;decline.disabled=false;toast("Could not update this request.");}
}
async function toggleLike(postId,liked,button){
  if(!currentUser)return;
  try{
    const postRef=doc(db,"posts",postId), likeRef=doc(db,"posts",postId,"likes",currentUser.uid);
    await runTransaction(db,async tx=>{
      const [postSnap,likeSnap]=await Promise.all([tx.get(postRef),tx.get(likeRef)]);
      if(!postSnap.exists())return;
      if(likeSnap.exists()){tx.delete(likeRef);tx.update(postRef,{likeCount:Math.max(0,(postSnap.data().likeCount||0)-1)});}
      else{tx.set(likeRef,{userId:currentUser.uid,createdAt:serverTimestamp()});tx.update(postRef,{likeCount:(postSnap.data().likeCount||0)+1});}
    });
  }catch(error){console.error(error);toast("Like could not be saved. Please try again.");}
}
if(firebaseConfig.appId==="PASTE_FIREBASE_WEB_APP_ID_HERE"){
  showAuthError("Website Firebase setup is waiting for the Web App ID from Firebase Console.");
  $("authSubmit").disabled=true;
} else {
  const app=initializeApp(firebaseConfig);
  auth=getAuth(app);
  db=getFirestore(app);
  storage=getStorage(app);
  async function ensureUserProfile(user){
    const profileRef=doc(db,"users",user.uid);
    const existing=await getDoc(profileRef);
    if(!existing.exists()){
      const displayName=user.displayName||user.email?.split("@")[0]||"Friends Book member";
      await setDoc(profileRef,{uid:user.uid,displayName,username:(user.email||"").split("@")[0].toLowerCase(),photoUrl:user.photoURL||null,bio:"",createdAt:serverTimestamp(),updatedAt:serverTimestamp()});
    }
  }
  onAuthStateChanged(auth,async user=>{
    if(!user){showAuthError("");setSignedIn(null);return;}
    try{await ensureUserProfile(user);showAuthError("");setSignedIn(user);}
    catch(error){
      console.error("Could not prepare member profile:",error);
      setSignedIn(null);
      showAuthError(error.code==="permission-denied"?"Your account is signed in, but the database rules are not published yet. Please try again shortly.":"Could not finish setting up your profile. Check your connection and try again.");
    }
  });
  authForm.addEventListener("submit",async event=>{
    event.preventDefault();showAuthError("");
    const email=$("authEmail").value.trim(),password=$("authPassword").value;
    $("authSubmit").disabled=true;
    try{
      if(registerMode){
        const name=$("authName").value.trim();
        if(name.length<2)throw new Error("Please enter your name.");
        const credential=await createUserWithEmailAndPassword(auth,email,password);
        await updateProfile(credential.user,{displayName:name});
        await setDoc(doc(db,"users",credential.user.uid),{
          uid:credential.user.uid,displayName:name,username:email.split("@")[0].toLowerCase(),photoUrl:null,bio:"",createdAt:serverTimestamp(),updatedAt:serverTimestamp()
        });
        toast("Your Friends Book account is ready.");
      }else{
        await signInWithEmailAndPassword(auth,email,password);
      }
    }catch(error){
      const messages={"auth/email-already-in-use":"This email already has an account. Choose Sign in instead.","auth/invalid-email":"Enter a valid email address.","auth/weak-password":"Choose a stronger password with at least 6 characters.","auth/invalid-credential":"Email or password is incorrect.","auth/operation-not-allowed":"Email/password sign-in is not enabled in Firebase Authentication.","auth/unauthorized-domain":"This website domain is not authorized in Firebase Authentication. Add friends-book-9c249.web.app under Authentication > Settings > Authorized domains.","auth/network-request-failed":"Network connection failed. Check your internet and try again.","auth/too-many-requests":"Too many attempts. Wait a little and try again.","auth/user-disabled":"This account has been disabled. Contact the site administrator.","permission-denied":"Your account was created, but Firestore rules blocked profile setup. The database rules need to be published."};
      showAuthError(messages[error.code]||error.message||"Could not complete sign-in.");
    }finally{$("authSubmit").disabled=false;}
  });
  $("authToggle").addEventListener("click",()=>{
    registerMode=!registerMode;$("authName").hidden=!registerMode;$("authName").required=registerMode;
    $("authPassword").autocomplete=registerMode?"new-password":"current-password";
    $("authSubmit").textContent=registerMode?"Create account":"Sign in";
    $("authToggle").textContent=registerMode?"Already have an account? Sign in":"Create account";
    $("resetPassword").hidden=registerMode;showAuthError("");
  });
  $("resetPassword").addEventListener("click",async()=>{
    const email=$("authEmail").value.trim();if(!email){showAuthError("Enter your email address first.");return;}
    try{await sendPasswordResetEmail(auth,email);showAuthError("Password reset email sent. Check your inbox.");}
    catch(error){showAuthError(error.message);}
  });
  $("accountBtn").addEventListener("click",async()=>{
    if(auth.currentUser){await signOut(auth);toast("You have signed out.");}
    else authPanel.scrollIntoView({behavior:"smooth"});
  });
  $("profilePhoto").addEventListener("change",async()=>{const file=$("profilePhoto").files?.[0];if(!file)return;if(!file.type.startsWith("image/")||file.size>5*1024*1024){toast("Choose an image under 5 MB.");$("profilePhoto").value="";return;}try{const path="profiles/"+auth.currentUser.uid+"/avatar_"+Date.now();const uploaded=await uploadBytes(storageRef(storage,path),file,{contentType:file.type});const photoUrl=await getDownloadURL(uploaded.ref);await updateDoc(doc(db,"users",auth.currentUser.uid),{photoUrl,updatedAt:serverTimestamp()});await updateProfile(auth.currentUser,{photoURL:photoUrl});profileCache.delete(auth.currentUser.uid);toast("Profile photo updated.");}catch(error){console.error(error);toast("Photo upload failed. Check Firebase Storage setup and rules.");}});
  $("saveProfile").addEventListener("click",async()=>{
    const displayName=$("profileName").value.trim(),bio=$("profileBio").value.trim();
    if(displayName.length<2){toast("Name must contain at least 2 characters.");return;}
    $("saveProfile").disabled=true;
    try{
      await updateDoc(doc(db,"users",auth.currentUser.uid),{displayName,bio,updatedAt:serverTimestamp()});
      await updateProfile(auth.currentUser,{displayName});
      profileCache.delete(auth.currentUser.uid);
      toast("Profile updated.");
    }catch(error){console.error(error);toast("Profile update failed. Check Firestore rules.");}
    finally{$("saveProfile").disabled=false;}
  });


  $("groupForm").addEventListener("submit",async event=>{event.preventDefault();const name=$("groupName").value.trim(),description=$("groupDescription").value.trim();if(!name)return;try{await addDoc(collection(db,"groups"),{name,description,ownerUid:currentUser.uid,createdAt:serverTimestamp()});$("groupForm").reset();toast("Group created.");loadGroups();}catch(e){console.error(e);toast("Could not create group.");}});
  $("pageForm").addEventListener("submit",async event=>{event.preventDefault();const name=$("pageName").value.trim(),description=$("pageDescription").value.trim();if(!name)return;try{await addDoc(collection(db,"pages"),{name,description,ownerUid:currentUser.uid,createdAt:serverTimestamp()});$("pageForm").reset();toast("Page created.");loadPages();}catch(e){console.error(e);toast("Could not create page.");}});
  $("eventForm").addEventListener("submit",async event=>{event.preventDefault();const title=$("eventTitle").value.trim(),details=$("eventDetails").value.trim(),location=$("eventLocation").value.trim(),date=$("eventDate").value;if(!title||!date)return;try{await addDoc(collection(db,"events"),{title,details,location,eventDate:new Date(date),creatorUid:currentUser.uid,createdAt:serverTimestamp()});$("eventForm").reset();toast("Event created.");loadEvents();}catch(e){console.error(e);toast("Could not create event.");}});

  const storyInput=$("storyFile");
  $("addStoryBtn").addEventListener("click",()=>storyInput.click());
  storyInput.addEventListener("change",async()=>{
    const file=storyInput.files?.[0];if(!file)return;
    if(!file.type.startsWith("image/")||file.size>5*1024*1024){toast("Choose an image under 5 MB.");storyInput.value="";return;}
    const button=$("addStoryBtn");button.disabled=true;
    try{
      const path="stories/"+auth.currentUser.uid+"/"+Date.now()+"_"+file.name.replace(/[^a-zA-Z0-9._-]/g,"_");
      const uploaded=await uploadBytes(storageRef(storage,path),file,{contentType:file.type});
      const mediaUrl=await getDownloadURL(uploaded.ref);
      await addDoc(collection(db,"stories"),{authorId:auth.currentUser.uid,mediaUrl,createdAt:serverTimestamp(),expiresAt:new Date(Date.now()+24*60*60*1000)});
      toast("Your story is live for 24 hours.");
    }catch(error){console.error(error);toast("Story upload failed. Check Storage and Firestore rules.");}
    finally{button.disabled=false;storyInput.value="";}
  });

  const mediaInput=$("mediaFile");
  $("photoBtn").addEventListener("click",()=>{mediaInput.accept="image/*";mediaInput.click();});
  $("videoBtn").addEventListener("click",()=>{mediaInput.accept="video/*";mediaInput.click();});
  $("postBtn").addEventListener("click",async()=>{
    const text=$("postText").value.trim(),file=mediaInput.files && mediaInput.files[0];
    if(!text&&!file){toast("Write something or choose a photo/video.");return;}
    if(file){
      const imageFile=file.type.startsWith("image/"),videoFile=file.type.startsWith("video/");
      if(!imageFile&&!videoFile){toast("Choose a valid image or video.");return;}
      if(file.size>(imageFile?5242880:52428800)){toast(imageFile?"Images must be under 5 MB.":"Videos must be under 50 MB.");return;}
    }
    $("postBtn").disabled=true;
    try{
      let mediaUrl=null,mediaType=null;
      if(file){
        const safeName=file.name.replace(/[^a-zA-Z0-9._-]/g,"_");
        const path="posts/"+auth.currentUser.uid+"/"+Date.now()+"_"+safeName;
        const uploaded=await uploadBytes(storageRef(storage,path),file,{contentType:file.type});
        mediaUrl=await getDownloadURL(uploaded.ref);
        mediaType=file.type.startsWith("video/")?"video":"image";
      }
      await addDoc(collection(db,"posts"),{authorId:auth.currentUser.uid,text,mediaUrl,mediaType,likeCount:0,createdAt:serverTimestamp()});
      $("postText").value="";mediaInput.value="";toast("Your post is published.");
    }catch(error){console.error(error);toast("Post failed. Check Firestore and Storage rules.");}
    finally{$("postBtn").disabled=false;}
  });
  $("search").addEventListener("keydown",async event=>{
    if(event.key!=="Enter")return;
    const term=event.target.value.trim();
    if(!term)return;
    if(!auth.currentUser){toast("Sign in to find people.");return;}
    const panel=$("peopleResults"),list=$("peopleList");
    panel.hidden=false;list.textContent="Searching…";
    try{
      const found=await getDocs(query(collection(db,"users"),where("displayName","==",term),limit(10)));
      list.replaceChildren();
      const people=found.docs.filter(item=>item.id!==auth.currentUser.uid);
      if(!people.length){list.textContent="No matching people found. Try the person's exact display name.";return;}
      for(const person of people){
        const data=person.data(),row=document.createElement("div");
        row.style.cssText="display:flex;align-items:center;justify-content:space-between;gap:12px;padding:10px 0;border-top:1px solid #edf0f4";
        const label=document.createElement("strong");label.textContent=data.displayName||"Friends Book member";
        const add=document.createElement("button");add.className="primary";add.type="button";add.textContent="Add friend";
        add.addEventListener("click",async()=>{
          add.disabled=true;
          try{
            const existing=await getDocs(query(collection(db,"friendRequests"),where("fromUid","==",auth.currentUser.uid),where("toUid","==",person.id),where("status","==","pending"),limit(1)));
            if(!existing.empty){add.textContent="Request sent";return;}
            const requestRef=await addDoc(collection(db,"friendRequests"),{fromUid:auth.currentUser.uid,toUid:person.id,status:"pending",createdAt:serverTimestamp()});
            await addDoc(collection(db,"notifications"),{actorUid:auth.currentUser.uid,recipientUid:person.id,requestId:requestRef.id,title:"New friend request",body:(auth.currentUser.displayName||"Someone")+" sent you a friend request.",type:"friend_request",read:false,createdAt:serverTimestamp()});
            add.textContent="Request sent";toast("Friend request sent.");
          }catch(error){console.error(error);add.disabled=false;toast("Could not send request. Check Firestore rules.");}
        });
        row.append(label,add);list.append(row);
      }
    }catch(error){console.error(error);list.textContent="People search could not load. Check Firestore rules.";}
  });
}

$("chatForm").addEventListener("submit",async event=>{event.preventDefault();const textValue=$("chatInput").value.trim();if(!textValue||!activeConversationId)return;const button=$("chatForm").querySelector("button");button.disabled=true;try{await addDoc(collection(db,"conversations",activeConversationId,"messages"),{authorId:currentUser.uid,text:textValue,createdAt:serverTimestamp()});await updateDoc(doc(db,"conversations",activeConversationId),{updatedAt:serverTimestamp()});$("chatInput").value="";}catch(error){console.error(error);toast("Message could not be sent.");}finally{button.disabled=false;}});
document.querySelectorAll("[data-view]").forEach(button=>button.addEventListener("click",()=>{const view=button.dataset.view;document.querySelectorAll("[data-view]").forEach(item=>item.classList.toggle("active",item.dataset.view===view));$("feedTitle").textContent=view==="Home"?"Your feed":view;const friends=$("friendsPanel"),messages=$("messagesPanel"),requests=$("friendRequestsPanel"),notifications=$("notificationsPanel"),saved=$("savedPanel"),videos=$("videosPanel"),settings=$("settingsPanel");friends.hidden=view!=="Friends"||!currentUser;messages.hidden=view!=="Messages"||!currentUser;requests.hidden=view!=="Friends"||!currentUser;notifications.hidden=view!=="Notifications"||!currentUser;saved.hidden=view!=="Saved"||!currentUser;videos.hidden=view!=="Videos"||!currentUser;settings.hidden=view!=="Settings"||!currentUser;$("groupsPanel").hidden=view!=="Groups"||!currentUser;$("pagesPanel").hidden=view!=="Pages"||!currentUser;$("eventsPanel").hidden=view!=="Events"||!currentUser;if(view==="Friends"&&currentUser)loadFriends();if(view==="Notifications"&&currentUser)loadNotifications();if(view==="Saved"&&currentUser)loadSavedPosts();if(view==="Videos"&&currentUser)loadVideos();if(view==="Settings"&&currentUser)loadBlockedUsers();if(view==="Groups"&&currentUser)loadGroups();if(view==="Pages"&&currentUser)loadPages();if(view==="Events"&&currentUser)loadEvents();if(view==="Messages"&&currentUser){$("chatWindow").hidden=!activeConversationId;$("messagesList").hidden=false;}if(view==="Profile"&&currentUser){$("profileEditor").scrollIntoView({behavior:"smooth"});}if(view==="Home"){$("peopleResults").hidden=true;}}));
