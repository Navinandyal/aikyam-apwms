import React,{useEffect,useId,useRef,useState} from 'react';
import {Icon} from './workspace.jsx';
import './record-dialog.css';

// Native modal top layer provides inert background, focus containment and keyboard navigation.
export function RecordDialog({title,subtitle,kind,dirty=false,busy=false,error,close,children}){
 const dialog=useRef(null),timer=useRef(null),id=useId(),descriptionId=useId(),errorRef=useRef(null),[discard,D]=useState(false),[closing,C]=useState(false);
 useEffect(()=>{
  const el=dialog.current,previous=document.activeElement,previousOverflow=document.body.style.overflow;
  el.showModal();document.body.style.overflow='hidden';
  const first=el.querySelector('[data-initial-focus]:not(:disabled)')||el.querySelector('button:not(:disabled)');first?.focus({preventScroll:true});
  return()=>{clearTimeout(timer.current);if(el.open)el.close();document.body.style.overflow=previousOverflow;if(previous?.isConnected)previous.focus({preventScroll:true})};
 },[]);
 useEffect(()=>{if(error&&errorRef.current){errorRef.current.scrollIntoView({block:'nearest',behavior:'instant'});errorRef.current.focus({preventScroll:true})}},[error]);
 function exit(){if(busy||closing)return;D(false);C(true);timer.current=setTimeout(close,matchMedia('(prefers-reduced-motion: reduce)').matches?0:150)}
 function requestClose(){if(busy||closing)return;dirty?D(true):exit()}
 return <dialog ref={dialog} className={'record-dialog'+(closing?' closing':'')} aria-labelledby={id} aria-describedby={descriptionId} onCancel={e=>{e.preventDefault();requestClose()}} onClick={e=>{if(e.target===dialog.current){const rect=dialog.current.getBoundingClientRect();if(e.clientX<rect.left||e.clientX>rect.right||e.clientY<rect.top||e.clientY>rect.bottom)requestClose()}}}>
  <header className="rd-header"><span className="rd-symbol"><Icon name={kind==='projects'?'folder':kind==='sprints'?'clock':kind==='bugs'?'alert':'layers'} size={21}/></span><div><h2 id={id}>{title}</h2><p id={descriptionId}>{subtitle}</p></div><button className="rd-close" type="button" aria-label="Close dialog" disabled={busy||closing} onClick={requestClose}><Icon name="close" size={21}/></button></header>
  {discard&&<div className="rd-discard" role="alert"><div><b>Discard unsaved changes?</b><small>Your changes have not been saved.</small></div><button className="btn" type="button" onClick={()=>D(false)}>Keep editing</button><button className="btn danger" type="button" onClick={exit}>Discard</button></div>}
  {error&&<div ref={errorRef} tabIndex={-1} className="rd-error error" role="alert">{error}</div>}
  {children({requestClose,finish:()=>{C(true);timer.current=setTimeout(close,matchMedia('(prefers-reduced-motion: reduce)').matches?0:150)}})}
 </dialog>
}
