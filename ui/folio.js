const $ = s=>document.querySelector(s)
const esc = s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]))
const paths={
 history:'M3 11a9 9 0 1 1 2.4 7.1M3 5v6h6m3-4v5l3 2',
 feed:'M3 5.5Q3 4 4.5 4h15Q21 4 21 5.5v13q0 1.5-1.5 1.5h-15Q3 20 3 18.5zM7 8h4v4H7zM14.5 8H17m-2.5 4H17M7 16h10',
 bookmark:'M6 4q0-1 1-1h10q1 0 1 1v17l-6-4-6 4z',
 feedback:'M4 3.5h16q1 0 1 1v12q0 1-1 1H9l-5 4v-4q-1 0-1-1v-12q0-1 1-1zM7 9h10m-10 4h6',
 search:'M18 10.5a7.5 7.5 0 1 0-15 0 7.5 7.5 0 1 0 15 0M16 16l5 5',
 sync:'M3 11a9 9 0 0 1 15-6l3 3m0-5v5h-5m5 5a9 9 0 0 1-15 6l-3-3m0 5v-5h5',
 up:'M6 14l6-6 6 6',down:'M6 9l6 6 6-6',left:'M15 5l-7 7 7 7', right:'M9 5l7 7-7 7',
 calendar:'M5 5h14a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2zM7 3v4m10-4v4M3 10h18',
 plus:'M5 12h14M12 5v14',close:'M5 5l14 14m0-14L5 19',
 tuning:'M3 6h4m4 0h10M3 12h10m4 0h4M3 18h6m4 0h8M7 6a2 2 0 1 0 4 0 2 2 0 1 0-4 0M13 12a2 2 0 1 0 4 0 2 2 0 1 0-4 0M9 18a2 2 0 1 0 4 0 2 2 0 1 0-4 0',
 ext:'M6 18 18 6M7 6h11v11',
 pdf:'M14 3H6q-1 0-1 1v16q0 1 1 1h12q1 0 1-1V8zM14 3v5h5M9 12h6m-6 4h4',
 like:'M3 10h4v11H3zM7 11c4-3 5-6 5-9 3 0 4 2 3 7h4q3 0 2 4l-2 6q-.6 2-3 2H7',
 dislike:'M3 3h4v11H3zM7 13c4 3 5 6 5 9 3 0 4-2 3-7h4q3 0 2-4l-2-6q-.6-2-3-2H7',
 bars:'M4 18v-3m5 3v-6m5 6V9m5 9V5',
 abstract:'M4 5h16M4 10h16M4 15h16M4 20h10',
 compact:'M3 6h2m4 0h12M3 12h2m4 0h12M3 18h2m4 0h12',
 highlight:'M12 4q0 8 8 8-8 0-8 8 0-8-8-8 8 0 8-8zM19 1v6m-3-3h6',
 copy:'M9 9h11v12H9zM5 15H3V3h11v2',
 check:'M4 13l5 5L20 6',
 pencil:'m4 16 12-12q1-1 2 0l2 2q1 1 0 2L8 20l-5 1zM14 6l4 4',
}
const icon = name=>`<svg aria-hidden="true" class="icon" viewBox="0 0 24 24"><path d="${paths[name]}"/></svg>`
const math = value=>{
 const re=/\$\$([^$]+)\$\$|(?<!\\)\$([^$\n]+?)\$|\\\((.+?)\\\)|\\\[(.+?)\\\]/g
 let out='',i=0
 for(const m of value.matchAll(re)){
  out+=esc(value.slice(i,m.index))
  i=m.index+m[0].length
  try{
   out+=katex.renderToString(m[1]||m[2]||m[3]||m[4],{
     displayMode:false,throwOnError:true,trust:false,strict:'ignore',maxSize:5,maxExpand:350,
     macros:{'\\be':'','\\ee':'','\\Br':'\\mathrm{Br}','\\BR':'\\mathrm{BR}','\\GeV':'\\mathrm{GeV}','\\TeV':'\\mathrm{TeV}'}
   })
  }catch{out+=esc(m[0])}
 }
 return out+esc(value.slice(i))
}
const palette={
 'hep-ph':['#a99dff','#eeeeff','#534ab4'],
 'hep-ex':['#6fd3cd','#e2f5f2','#13756e'],
 'hep-th':['#f3b577','#fff0e2','#965327'],
 'astro-ph.CO':['#91bdf8','#e6f0ff','#285e9a'],
 'astro-ph.HE':['#f09bb8','#fceaf3','#9e3f6b'],
 'hep-lat':['#c1d783','#f1f6df','#5a712e'],
 'nucl-th':['#78cfe7','#e7f6fc','#266887']
}
const colors=cat=>palette[cat]||Object.values(palette)[[...cat].reduce((n,c)=>n+c.charCodeAt(0),0)%7]
const initials=name=>esc(name.split(' ').map(w=>w[0]).filter((_,i,a)=>!i||i==a.length-1).join('').toUpperCase())
const daystr=(day,options={weekday:'long',month:'short',day:'numeric',year:'numeric'})=>new Date(day+'T12:00:00').toLocaleDateString('en-US',options)
const pad=n=>String(n).padStart(2,'0')
const arxivLink=p=>/^(\d{4}\.\d{4,5}|[a-z-]+\/\d{7})$/.test(p.id)?`<a href="https://arxiv.org/abs/${esc(p.id)}">${math(p.title)}</a>`:math(p.title)
const work=p=>`<div class="work"><span>${esc(p.date.slice(0,4))}</span><span class="math">${arxivLink(p)}</span></div>`
const smallbtn=(act,label,img,disabled=false)=>`<button data-act="${act}" title="${label}" aria-label="${label}" class="tiny" ${disabled?'disabled':''}>${icon(img)}</button>`
const batchSize=12
const linux=navigator.platform.startsWith('Linux')
if(linux)$('#searchBox kbd').textContent='Ctrl F'
let state, library='daily', subject='', mode='abstract', shown=0, filter='', filtered=[], cursor=-1, loading=false, changing=false, staged=[], toastTimer, revision=0
const expandedCards=new Set(), authors=new Set(), reasons=new Set(), generated=new Map()
async function api(op,args={}){
 const raw=await window.webkit.messageHandlers.folio.postMessage({op,key:state?.key??null,scope:state?.summaryScope,...args})
 const res=JSON.parse(raw)
 if(res.error) throw Error(res.error)
 return res.result
}
function toast(text,action='',label='',duration=3200){
 const t=$('#toast')
 t.innerHTML=esc(text)+(action?`<button data-act="${action}">${label}</button>`:'')
 t.classList.add('show')
 clearTimeout(toastTimer)
 toastTimer=setTimeout(()=>t.classList.remove('show'),duration)
}
function failure(e){
 const msg=e.message||String(e)
 if($('#dialog').open && $('.error')) $('.error').textContent=msg
 else toast(msg,'','',7000)
}
let ai={}, pending=null
const summaryErrors=new Map()
function clearSummaries(){
 generated.clear()
 summaryErrors.clear()
 if(pending){
  pending.cancelled=true
  api('cancelSummary').catch(failure)
 }
}
async function setUpAI(){
 if(pending)return toast('Finish or cancel the current summary first.')
 const options=await api('summarySettings',{legacy:state.prefs.model})
 if(!options.saved)return
 ai=options
 clearSummaries()
 if(mode==='ai'&&!ai.enabled)mode='abstract'
 render(false)
 toast(ai.enabled?'Settings saved. Choose AI summary on a paper.':'AI summaries turned off.')
}
function summaryText(result){
 const lines=result.answer.split(/\n+/).map(line=>{
  const [,heading,body]=line.trim().match(/^\**(Finding|Approach|Caveat|Relevance)\**\s*[:—–-]\**\s*(.*)$/i)||[]
  return heading?'<p><strong>'+esc(heading)+'</strong> '+math(body)+'</p>':'<p>'+math(line)+'</p>'
 }).join('')
 return '<div class="summary math"><div class="mini">'+esc(result.source)+' · '+esc(result.model)+'</div>'+lines+
   '<small>Check claims against the paper.</small></div>'
}
function refreshCard(id){
 const p=filtered.find(p=>p.id===id)
 const node=p&&$('[data-rank="'+p.rank+'"]')
 if(node)repaint(node,p)
}
async function generateSummary(p,abstractOnly=false){
 if(!ai.enabled)return setUpAI()
 if(pending)return toast('Finish or cancel the current summary first.')
 if(mode!=='ai'){
  const y=$('[data-rank="'+p.rank+'"]')?.getBoundingClientRect().top
  mode='ai'
  render(false)
  const node=$('[data-rank="'+p.rank+'"]')
  if(node&&y!=null)$('#scroller').scrollTop+=node.getBoundingClientRect().top-y
 }
 expandedCards.delete(p.id)
 if(generated.has(p.id)){
  refreshCard(p.id)
  return
 }
 const task={id:p.id,cancelled:false}
 pending=task
 summaryErrors.delete(p.id)
 refreshCard(p.id)
 try{
  const paper=await api('summaryContext',{library,id:p.id,day:p.date})
  if(task.cancelled)return
  const result=await api('generate',{paper,abstractOnly,legacy:state.prefs.model})
  if(!task.cancelled&&!result.cancelled)generated.set(p.id,result)
 }catch(e){
  if(!task.cancelled)summaryErrors.set(p.id,e.message||String(e))
 }finally{
  pending=null
  refreshCard(p.id)
 }
}

function matchesSubject(p,code){
 const choices=state.subjects[code]
 return p.categories.some(c=>choices.includes(c)||choices.includes(c.split('.')[0]))
}
function sidebar(){
 const marks=Object.values(state.marks)
 const nav=(act,title,img,count)=>`<button data-act="${act}" class="${library==act?'current':''}" ${library==act?'aria-current="page"':''}>${icon(img)}${title}<span class="count">${count||''}</span></button>`
 $('#nav').innerHTML=nav('daily','Daily feed','feed',library=='daily'?state.papers.length:'')+
   nav('catchup','Catch up','history',library==='catchup'?state.papers.length:'')+
   nav('saved','Saved','bookmark',marks.filter(m=>m.saved).length)+nav('feedback','Feedback','feedback',marks.filter(m=>m.vote).length)
 $('#subjects').innerHTML=`<div class="sectiontitle"><span class="mini">Subjects</span>${smallbtn('subjects','Edit arXiv subjects','plus')}</div>
  <div class="subjects">${state.prefs.categories.map(c=>{
    const count=state.papers.filter(p=>matchesSubject(p,c)).length
    return `<button data-act="category" data-value="${esc(c)}" aria-pressed="${c===subject}" class="${c===subject?'current':''}" title="Filter by ${esc(c)}"><span class="dot" style="--dot:${colors(c)[0]}"></span>${esc(c)}<span class="count">${count}</span></button>`
  }).join('')}</div>`
 const p=state.profile
 $('#tools').innerHTML=`<button data-act="summarySettings">${icon('highlight')}AI summaries</button>
 <button data-act="preferences">${icon('tuning')}Tune ranking</button>
 <button class="profile" data-act="profile" title="Research profile · ${esc(p.name)}"><span class="avatar">${initials(p.name)}</span><div><strong>${esc(p.name)}</strong><small>${p.works.length} publications</small></div>${icon('right')}</button>`
}
function findPapers(){
 const q=$('#query').value.toLowerCase().trim().split(/\s+/).filter(Boolean)
 filtered=state.papers.filter(p=>{
  if(subject&&!matchesSubject(p,subject))return false
  if(library==='feedback'&&filter&&state.marks[p.id]?.vote!==Number(filter)) return false
  if(!q.length) return true
  const txt=[p.id,p.title,...p.authors,...p.categories,p.abstract].join(' ').toLowerCase()
  return q.every(w=>txt.includes(w))
 })
}

function rangeLabel({first,last}){
 if(first===last)return daystr(first)
 const options={month:'short',day:'numeric'}
 if(first.slice(0,4)!==last.slice(0,4))options.year='numeric'
 return `${daystr(first,options)} – ${daystr(last,{...options,year:'numeric'})}`
}
function historyDays(){
 const range=state.catchup
 return range?1+(Date.parse(range.last)-Date.parse(range.first))/86400000:7
}
function header(){
 const daily=library==='daily', history=library==='catchup', n=filtered.length, idx=state.days.indexOf(state.day)
 const source=history?state.catchup:state
 const check=source.checked?new Date(source.checked*1000):null
 const shortTime=check?.toLocaleTimeString('en-GB',{hour:'2-digit',minute:'2-digit'})
 const time=check&&check.toDateString()==new Date().toDateString()?shortTime:check?.toLocaleDateString('en-GB',{day:'numeric',month:'short'})

 const count=`${n.toLocaleString()} paper${n!=1?'s':''}`
 const titles={daily:'Daily feed',catchup:'Catch up',saved:'Saved papers',feedback:'Feedback'}
 $('#heading').innerHTML=`<h1>${titles[library]}</h1>
   <p>${count}${daily||history?' ranked by relevance':''}${time&&(daily||history)?`<span class="optional" title="${esc(check.toLocaleString())}"> &nbsp;·&nbsp; Checked ${esc(time)}</span>`:''}</p>`
 const refreshTitle=(history?'Refresh catch-up range':'Refresh arXiv')+(linux?' (Ctrl+R)':' (⌘R)')
 $('#refresh').title=refreshTitle
 $('#refresh').setAttribute('aria-label',refreshTitle)
 const date=state.days.length?`<label class="datepicker">${icon('calendar')}${daystr(state.day)}${state.days.length>1?icon('down'):''}<select aria-label="Edition date" id="edition" ${state.days.length<2?'disabled':''}>${state.days.map(d=>`<option value="${d}" ${d==state.day?'selected':''}>${daystr(d)}</option>`).join('')}</select></label>`:'Latest edition'
 const filterSwitch=library==='saved'?'Most recently updated':`<div class="filters">${[['','All'],['1','Interesting'],['-1','Less relevant']].map(([key,title])=>`<button data-act="filter" data-value="${key}" class="${key==filter?'on':''}">${title}</button>`).join('')}</div>`
 const segment=(value,title,img,cls='')=>`<button data-act="mode" data-value="${value}" class="${cls} ${mode===value?'on':''}" aria-pressed="${mode===value}" aria-label="${title}" title="${title}">${icon(img)}${cls?'':title}</button>`

 let controls=filterSwitch
 if(daily)controls=date+(state.days.length>1?smallbtn('older','Previous edition','left',idx>=state.days.length-1)+smallbtn('newer','Next edition','right',idx<=0):'')
 if(history)controls=`<button class="datepicker" data-act="catchup" title="Change submission dates (UTC)">${icon('calendar')}${rangeLabel(source)}${icon('down')}</button><span class="datehint optional">Submitted · UTC</span>`
 $('#controls').innerHTML=`<div class="datebox">${controls}</div>
 <div class="seg" aria-label="Display mode">${segment('abstract','Abstracts','abstract')}${segment('ai','AI summaries','highlight')}${segment('brief','Excerpts','abstract','compact')}${segment('compact','Compact list','compact','compact')}</div>`
 let notice=''
 if(mode==='ai')notice+=`<div class="notice info">${ai.enabled?`${esc(ai.label)} · ${ai.pdf?'Abstract + PDF excerpts':'Abstract only'}${ai.personalize?' · Personalized':''}. Choose AI summary on each paper.`:'Choose a provider to generate summaries on demand.'} <button data-act="summarySettings">${ai.enabled?'Settings':'Set up AI'}</button></div>`
 if((daily||history)&&source.warning)notice+=`<div class="notice">${esc(source.warning)} <button data-act="refresh">Try again</button></div>`
 if(daily&&state.day&&state.issueCategories.slice().sort().join()!=state.prefs.categories.slice().sort().join())notice+=`<div class="notice info">This edition used a different subject selection. <button data-act="refresh">Fetch latest</button></div>`
 if(subject)notice+=`<div class="notice info">Showing ${esc(subject)} papers, including cross-listings. <button data-act="clearSubject">Clear filter</button></div>`
 $('#notice').innerHTML=notice
}
function brief(p){
 const parts=p.digest.split('\n\n')
 const quote=parts.pop()
 return `<div class="brief math">${parts.length?`<span class="insight">${math(parts.join(' '))}</span>`:''}<div class="quote"><div class="mini">Abstract excerpt</div>${math(quote)}</div></div>`
}
function why(p){
 return `<div class="details"><p><b>${p.score} relevance points</b> · ${esc(p.reasons.join(' · ')||'Limited overlap with your publication history.')}</p>
 <small>Scores combine topic similarity, recent publications and your feedback. They are on a 0–100 scale and do not represent probabilities.</small>
 ${p.related.length?`<div class="mini">Related research</div>${p.related.map(r=>`<div class="math">${arxivLink(r)}</div>`).join('')}`:''}</div>`
}
// Keep whole words and equations together. WebKit line clamping loses
// mathematical superscripts and can count nested math as extra lines.
function excerpt(text){
 const max=window.innerWidth<930?185:window.innerWidth<1090?240:290
 if(text.length<max+34)return text
 let i=0, delimiters=false
 for(const part of text.split(/(\s+)/)){
  if(!delimiters&&i>=max)break
  i+=part.length
  if((part.match(/\$/g)||[]).length%2)delimiters=!delimiters
 }
 return i<text.length?text.slice(0,i).trimEnd()+'…':text
}
function card(p){
 const m=state.marks[p.id]||{}, vote=m.vote, i=p.rank, cat=p.categories[0], [,bg,fg]=colors(cat), expanded=expandedCards.has(p.id)
 const show=authors.has(p.id), max=4, hidden=p.authors.length-max, compact=mode=='compact'&&!expanded, digest=mode=='brief'&&!expanded
 const answer=generated.get(p.id), showAI=answer&&!expanded&&mode==='ai'
 const waiting=pending?.id===p.id, error=summaryErrors.get(p.id)
 const text=showAI?summaryText(answer):digest?brief(p):!compact?`<div class="math abstract ${expanded?'':'clipped'}">${math(expanded?p.abstract:excerpt(p.abstract))}</div>`:''
 return `<article data-rank="${i}" class="card ${compact?'compact':''}">
  <div class="line"><div class="metadata">
   ${(library==='daily'||library==='catchup')?`<span class="num" aria-label="Rank ${i}">${pad(i)}</span>`:`<span>${daystr(p.date,{month:'short',day:'numeric'})}</span>`}
   <span class="tag" style="--tag-bg:${bg};--tag-fg:${fg}" title="${esc(p.categories.join(', '))}">${esc(cat)}</span>
   <a class="identifier" href="https://arxiv.org/abs/${esc(p.id)}">arXiv:${esc(p.id)}</a>
   ${library==='catchup'?`<span class="submitted" title="Submitted ${esc(p.date)} UTC">${daystr(p.date,{month:'short',day:'numeric'})}</span>`:''}
  </div><div class="relevance">
   <button class="match" data-act="why" aria-expanded="${reasons.has(p.id)}" title="Why this paper? See the score and related research">${icon('bars')}${p.score} pts ${icon(reasons.has(p.id)?'up':'down')}</button>
   <button class="bookmark ${m.saved?'selected':''}" data-act="save" aria-pressed="${!!m.saved}" aria-label="${m.saved?'Remove from saved':'Save paper'}" title="${m.saved?'Remove from saved':'Save paper'}">${icon('bookmark')}</button>
  </div></div>
  <h2 class="math">${arxivLink(p)}</h2>
  <div class="authors">${esc((show?p.authors:p.authors.slice(0,max)).join(', '))}${hidden>0?`<button data-act="authors">${show?'Show fewer':'+'+hidden+' more'}</button>`:''}</div>
  ${text}
  ${waiting?`<div class="ai-status" role="status">${icon('sync')} Summarizing… <button data-act="cancelSummary">Cancel</button></div>`:''}
  ${error?`<div class="ai-error" role="alert">${esc(error)} ${ai.pdf?'<button data-act="abstractOnly">Try abstract only</button>':''} <button data-act="summarySettings">Settings</button></div>`:''}
  ${reasons.has(p.id)?why(p):''}
  <div class="foot">
   <div class="left"><button class="readmore" ${!expanded&&!digest&&!compact&&!showAI&&excerpt(p.abstract)===p.abstract?'hidden':''} data-act="expand" aria-expanded="${expanded}">${expanded?(answer&&mode==='ai'?'Back to AI summary':mode=='brief'?'Back to excerpts':'Show less'):(digest||compact||showAI?'Full abstract':'Read more')}${icon(expanded?'up':'down')}</button>
    <a class="footlink" href="https://arxiv.org/pdf/${esc(p.id)}">PDF${icon('ext')}</a>
    <button data-act="${showAI?'clearAI':'summary'}" ${waiting?'disabled':''} title="${esc(ai.enabled?ai.label:'Choose a model to summarize papers')}">${icon('highlight')}${showAI?'Clear summary':answer?'Show summary':ai.enabled?'AI summary':'Set up AI'}</button>
    <button data-act="copy" aria-label="Copy arXiv link" title="Copy arXiv link">${icon('copy')}</button>
   </div>
   <div class="right"><button class="${vote===1?'chosen':''}" aria-pressed="${vote===1}" aria-label="Interesting" title="Interesting · rank similar papers higher" data-act="like">${icon('like')}<span>Interesting</span></button>
    <button class="${vote===-1?'votedDown':''}" aria-pressed="${vote===-1}" aria-label="Less relevant" title="Less relevant · rank similar papers lower" data-act="dislike">${icon('dislike')}<span>Less relevant</span></button></div>
  </div>
 </article>`
}
function empty(){
 const daily=library=='daily', searching=subject||$('#query').value.trim()||filter

 if(!searching&&library==='catchup')return `<div class="empty">${icon('history')}<h2>No public submissions in this range</h2><p>arXiv may still be processing recent papers. Try a longer period or check the daily announcements.</p><button class="outlined" data-act="catchup">Change range</button></div>`
 const title=searching?'No matches':daily?'No edition yet':library=='saved'?'No saved papers':'No feedback yet'
 const info=searching?'Try a different search or clear the current filters.':daily?'On days without announcements, arXiv may return an empty feed. Folio will check again in the morning.':library=='saved'?'Use the bookmark on a paper to keep it here. Saved papers stay available after an edition leaves your feed.':'Mark a paper as interesting or less relevant to guide future rankings. You can revise each choice here.'
 return `<div class="empty">${icon(searching?'search':daily?'feed':library=='saved'?'bookmark':'feedback')}<h2>${title}</h2><p>${info}</p><button class="outlined" data-act="${searching?'clear':daily?'refresh':'daily'}">${searching?'Clear filters':daily?'Refresh now':'Browse daily feed'}</button></div>`
}

function appendBatch(size=batchSize){
 const end=Math.min(shown+size,filtered.length)
 if(shown>=end)return
 $('#list').insertAdjacentHTML('beforeend',filtered.slice(shown,end).map(card).join(''))
 shown=end
 $('#feedEnd').innerHTML=shown<filtered.length?
  `<button class="outlined" data-act="more">Show more papers${icon('down')}</button>`:
  `<span>End of list · ${shown.toLocaleString()} paper${shown===1?'':'s'}</span><button data-act="top">Back to top${icon('up')}</button>`
}
// Only typeset the next batch as the reader approaches the bottom.
// The button remains usable by keyboard and assistive technology.
const observer=new IntersectionObserver(entries=>{
 if(entries.some(entry=>entry.isIntersecting))appendBatch()
},{root:$('#scroller'),rootMargin:'0px 0px 950px 0px'})
observer.observe($('#feedEnd'))
function render(reset=true){
 if(!state?.profile)return
 const scroll=$('#scroller'), top=scroll.scrollTop, count=reset?batchSize:Math.max(shown,batchSize)
 shown=0
 cursor=-1
 state.papers.forEach((p,i)=>p.rank=i+1)
 findPapers()
 header()
 $('#list').innerHTML=filtered.length?'':empty()
 $('#feedEnd').replaceChildren()
 appendBatch(count)
 scroll.scrollTop=reset?0:top
}
function repaint(node,p){
 const y=node.getBoundingClientRect().top
 const focused=node.classList.contains('focused')
 node.outerHTML=card(p)
 const newNode=$('[data-rank="'+p.rank+'"]')
 if(focused) newNode.classList.add('focused')
 if(y<$('#scroller').getBoundingClientRect().top-50) newNode.scrollIntoView({block:'nearest'})
}
function resetFilters(){
 subject=''; filter=''; $('#query').value=''; expandedCards.clear(); authors.clear(); reasons.clear()
}
async function load(to=library, day=state?.day, reset=true){
 const token=++revision
 const response=await api('view',{library:to,day})
 const options=response.profile?await api('summaryStatus',{key:response.key,legacy:response.prefs.model,scope:response.summaryScope}):{}
 if(token!==revision)return
 if(state?.key!==response.key)clearSummaries()
 ai=options
 if(reset)resetFilters()
 state=response
 library=to
 if(!state.profile){
  $('#list').innerHTML=`<div class="empty"><h2>Welcome to Folio</h2><button class="primary" data-act="profile">Add a researcher</button></div>`
  return profile()
 }
 sidebar();render(reset)
}
async function sync(automatic=false){
 if(loading||!state?.profile)return
 loading=true
 $('#refresh').classList.add('busy')
 $('#refresh').disabled=true
 const key=state.key
 try{
  const result=await api(automatic?'morning':'refresh')
  if(result.skipped||state.key!==key)return
  if(library==='daily')await load('daily','',false)
  else await load(library,'',false)
  if(!automatic){
   toast(result.count?`Ranked ${result.count} papers for ${daystr(result.date,{month:'long',day:'numeric'})}.`:'No new papers. Your previous edition is still available.')
   if(library==='daily')render()
  }
 }catch(e){await load(library,state.day,false);failure(e)}
 finally{loading=false;$('#refresh').classList.remove('busy');$('#refresh').disabled=false}
}
window.checkEdition=async()=>{
 if(!state?.profile||loading||changing||$('#dialog').open)return
 try{
  const prev=state, data=await api('view',{library:'daily'})
  if(prev!==state||!data.profile||loading)return
  if(data.checked!==state.checked||data.warning!==state.warning){
   if(library==='daily'&&state.day===state.days[0]&&$('#scroller').scrollTop<10){
    state=data;sidebar();render(false)
   }else if(data.days[0]!==state.days[0]) toast('A new edition is ready.','daily','Open',10000)
  }
 }catch(e){failure(e)}
}


function modal(title,body,actions=''){
 $('#modal').innerHTML=`<div class="modalhead"><h2 id="modalHeading">${title}</h2>${smallbtn('close','Close','close')}</div>
  <div class="modalbody">${body}</div><div class="modalfoot"><div class="error" role="alert"></div>${actions||'<button class="outlined" data-act="close">Done</button>'}</div>`
 if(!$('#dialog').open)$('#dialog').showModal()
}

let fetchingHistory=false
function catchupDialog(days=historyDays()){
 const previous=state.catchup
 modal('Catch up',`<div class="formrow">
  <label for="days">Days to include</label>
  <div class="inline ranges"><input type="number" id="days" min="1" max="${state.maxCatchupDays}" step="1" required value="${days}">
   ${[3,7,14,30].map(n=>`<button data-act="range" class="outlined" data-value="${n}">${n} days</button>`).join('')}
  </div>
  <div class="hint" id="rangeHint" aria-live="polite"></div></div>
  <div class="note">Folio ranks public submissions across all ${state.prefs.categories.length} followed subject${state.prefs.categories.length===1?'':'s'}, including cross-listings. Each paper appears once.</div>
  <p>Dates refer to original submissions, including today in UTC. New submissions appear only after arXiv makes them public. Large searches can take a few minutes.</p>
  ${previous?`<button class="recent" data-act="previousSearch">${icon('history')}Open last search · ${rangeLabel(previous)}${icon('right')}</button>`:''}`,
  `<button class="outlined" data-act="close">Cancel</button><button class="primary" data-act="fetchHistory">Find papers</button>`)
 $('#days').addEventListener('input',rangeHint)
 rangeHint()
 $('#days').select()
}
function rangeHint(){
 const days=$('#days').valueAsNumber
 const last=new Date(), first=new Date(last)
 const valid=Number.isInteger(days)&&$('#days').validity.valid
 if(valid)first.setUTCDate(last.getUTCDate()-days+1)
 $('#rangeHint').textContent=valid?`${rangeLabel({first:first.toISOString().slice(0,10),last:last.toISOString().slice(0,10)})} · UTC`:`Enter 1 to ${state.maxCatchupDays} whole days.`
 $('[data-act=fetchHistory]').disabled=!valid
 for(const button of document.querySelectorAll('.ranges button'))button.setAttribute('aria-pressed',String(Number(button.dataset.value)===days))
}
async function fetchHistory(days){
 if(changing||fetchingHistory)return
 fetchingHistory=true
 changing=true
 modal('Catch up',`<div class="inline progress" role="status">${icon('sync')}<div><h3>Checking ${days===1?'today’s submissions':`the past ${days} days`}…</h3><p>Folio is fetching and ranking papers. Large searches can take a few minutes.</p></div></div>`,
  '<button class="outlined" data-act="close">Cancel</button>')
 try{
  const result=await api('catchup',{days})
  if(!result.cancelled)await load('catchup','')
  $('#dialog').close()
 }catch(e){
  catchupDialog(days)
  failure(e)
 }finally{
  fetchingHistory=false
  changing=false
 }
}
$('#dialog').addEventListener('cancel',e=>{
 if(fetchingHistory){e.preventDefault();action('close').catch(failure)}
})

function profileHead(p){
 return `<div class="inline profilehead"><span class="avatar">${initials(p.name)}</span><div><h3>${esc(p.name)}</h3><p>${esc(p.provider)} · ${p.works.length} publications</p></div></div>${p.note?`<div class="note">${esc(p.note)}</div>`:''}`
}
function profile(){
 const p=state.profile
 const selector=state.researchers.length>1?`<div class="formrow"><label for="researcher">Active researcher</label><select id="researcher">${state.researchers.map(r=>`<option value="${r.key}" ${r.key==state.key?'selected':''}>${esc(r.name)}</option>`).join('')}</select></div>`:''
 const update=p?`<div class="formrow">${profileHead(p)}<p>Enable the 07:15 daily refresh in the Folio menu. Folio checks for new publications weekly during refresh. Your ratings and saved papers stay on this computer.</p></div>`:''
 modal(p?'Research profile':'Set up Folio',
 `${update}${selector}<div class="formrow"><label for="source">${p?'Update or add a researcher':'Researcher'}</label><div class="inline"><input id="source" placeholder="Google Scholar or arXiv profile URL" autocomplete="off" spellcheck="false" value="${esc(p?.source)}"><button data-act="preview" class="outlined">Preview</button></div><div class="hint">Use a public Google Scholar profile, an arXiv /a/ link or a full name. Check the publication list before importing.</div></div>
 ${p?`<div class="formrow"><h3>Publications used for ranking</h3>${p.works.map(work).join('')}</div>`:''}`)
}
async function preview(){
 const source=$('#source').value.trim(), p=await api('preview',{source})
 if(!$('#dialog').open)return
 modal('Review profile',profileHead(p)+`<div class="note">${p.categories.length?'Suggested subjects for a new profile include '+p.categories.map(esc).join(', ')+'.':'Choose your arXiv subjects after importing.'} Existing profiles keep their saved papers, feedback and preferences.</div>${p.works.map(work).join('')}`,`<button class="outlined" data-act="profile">Back</button><button class="primary" data-act="activate" data-value="${esc(p.source)}">Use this profile</button>`)
}
async function selectResearcher(op,args){
 await api(op,args)
 $('#dialog').close()
 clearSummaries()
 await load('daily','')
 if(!state.profile.categories.length&&!state.days.length)return subjects()
 if(op=='activate'||state.due)await sync()
}
function preferences(){
 const cfg=state.prefs
 const textArea=(key,label,placeholder,values,hint)=>`<div class="formrow"><label for="${key}">${label}</label><textarea rows="2" id="${key}" placeholder="${placeholder}" spellcheck="false">${esc(values.join('\n'))}</textarea><div class="hint">${hint}</div></div>`
 modal('Tune ranking',`<div class="formrow"><label for="years">Recent work</label>
 <select id="years">${[[.5,'6 months'],[1,'1 year'],[2,'2 years · Default'],[4,'4 years'],[8,'8 years'],[20,'20 years']].map(([value,label])=>`<option value="${value}" ${value==cfg.half_life?'selected':''}>${label}</option>`).join('')}</select>
 <div class="hint">The main weight of a publication halves over this period. A smaller, slower component preserves older interests.</div></div>
 ${textArea('topics','Priority topics','e.g. rare B decays, light scalars, UHECR',cfg.topics,'One topic per line or separated by commas. Use specific terms or phrases.')}
 ${textArea('authors','Authors to follow','Full name or surname, one per line',cfg.authors,'An author match boosts a paper within the subjects you follow.')}
 ${textArea('seeds','Reference papers','arXiv ID or paper URL, one per line',cfg.seeds.map(s=>s.id),'Up to 15 papers. Folio looks for similar titles and abstracts.')}
 ${cfg.seeds.map(work).join('')}
 <div class="formrow"><button class="outlined" data-act="summarySettings">${icon('highlight')}AI summary settings…</button></div>
 <div class="note">Ratings guide the next refresh. Applying changes also reranks the current and latest editions. Archived editions and saved papers retain their earlier scores until reranked or saved again.</div>
 <p>Change subjects with the + next to Subjects in the sidebar.</p>`,
 `<button class="outlined" data-act="close">Cancel</button><button class="primary" data-act="apply">Apply &amp; rerank</button>`)
}
function subjects(){
 staged=[...state.prefs.categories]
 modal('Follow subjects',`<p>Folio ranks new papers and cross-listings from your selected arXiv subjects. Revisions and duplicates are excluded.</p>
 <div id="chips"></div><div class="formrow"><label for="category">Add an arXiv subject</label><div class="inline"><select id="category"></select><button data-act="addCat" class="outlined">${icon('plus')}Add</button></div>
 <div class="hint">Use an archive such as astro-ph to include all of its subfields.</div></div>`,
 `<button class="outlined" data-act="close">Cancel</button><button class="primary" data-act="applySubjects">Save subjects</button>`)
 chips()
}
function chips(){
 $('#chips').innerHTML=staged.map(c=>`<button data-act="removeCat" data-value="${esc(c)}" aria-label="Remove ${esc(c)}">${esc(c)}${icon('close')}</button>`).join('')
 $('#category').innerHTML=state.categories.filter(c=>!staged.includes(c)).map(c=>`<option>${esc(c)}</option>`).join('')
}
async function configure(categoriesOnly){
 const lines=(s,sep=/\n/)=>$(s).value.split(sep).map(v=>v.trim()).filter(Boolean)
 const prefs=categoriesOnly?{...state.prefs,categories:staged,seeds:state.prefs.seeds.map(s=>s.id)}:{
   authors:lines('#authors'),topics:lines('#topics',/[\n,]/),seeds:lines('#seeds'),half_life:Number($('#years').value),categories:state.prefs.categories
 }
 const result=await api('configure',{prefs,library,day:state.day})
 $('#dialog').close()
 clearSummaries()
 await load(categoriesOnly?'daily':library,categoriesOnly?'':state.day)
 if(result.refresh||(!state.days.length&&library==='daily'))await sync()
 else toast(categoriesOnly?'Subjects saved.':'Ranking updated.')
}
async function mark(node,p,act){
 const m=state.marks[p.id]||{saved:false,vote:0}, field=act==='save'?'saved':'vote'
 const value=act==='save'?Number(!m.saved):act==='like'?(m.vote===1?0:1):(m.vote===-1?0:-1)
 await api('mark',{library,id:p.id,day:p.date,field,value})
 state.marks[p.id]={...m,[field]:value}
 if(field=='vote'){
  toast(value?'Feedback saved for future rankings.':'Feedback removed.',(library==='daily'||library==='catchup')?'rerank':'','Rerank now')
 }else toast(value?'Saved to your library.':'Removed from saved papers.')
 if(library==='saved'&&field==='saved'&&!value||library==='feedback'&&field==='vote'&&!value){
  state.papers=state.papers.filter(q=>q.id!==p.id);render(false)
 }else if(filter)render(false)
 else repaint(node,p)
 sidebar()
}
async function withBusy(button,fn){
 if(changing)return
 changing=true
 if($('.error')) $('.error').textContent=''
 let label=button?.innerHTML
 if(button){button.disabled=true;button.innerHTML=icon('sync');button.querySelector('svg').classList.add('spin')}
 try{await fn()}
 finally{
  changing=false
  if(button?.isConnected){button.disabled=false; button.innerHTML=label}
 }
}
function toggle(set,id){if(set.has(id))set.delete(id);else set.add(id)}
async function action(act,b){
 if(fetchingHistory&&act!=='close')return
 const v=b?.dataset.value
 const node=b?.closest('.card')
 const p=node?filtered.find(p=>p.rank===Number(node.dataset.rank)):null
 if(!act)return
 $('#toast').classList.remove('show')
 if(act==='close'){
  if(!fetchingHistory)return $('#dialog').close()
  $('.progress h3').textContent='Cancelling…'
  return api('cancelCatchup')
 }
 if(act==='profile')return profile()
 if(act==='preview')return withBusy(b,preview)
 if(act==='activate')return withBusy(b,()=>selectResearcher('activate',{source:v}))
 if(!state?.profile)return
 switch(act){
  case 'daily':case 'saved':case 'feedback':return load(act,'')
  case 'catchup':return catchupDialog()
  case 'range':$('#days').value=v;return rangeHint()
  case 'fetchHistory':return fetchHistory($('#days').valueAsNumber)
  case 'previousSearch':$('#dialog').close();return load('catchup','')
  case 'refresh':return library==='catchup'?fetchHistory(historyDays()):sync()
  case 'search':$('#query').focus();$('#query').select();return
  case 'category':subject=subject===v?'':v;sidebar();return render()
  case 'clearSubject':subject='';sidebar();return render()
  case 'clear':resetFilters();sidebar();return render()
  case 'filter':filter=v;return render()
  case 'mode':mode=v;expandedCards.clear();return render()
  case 'more':return appendBatch()
  case 'top':$('#scroller').scrollTop=0;$('#list .focused')?.classList.remove('focused');cursor=-1;return
  case 'older':case 'newer':return load('daily',state.days[state.days.indexOf(state.day)+(act==='older'?1:-1)])
  case 'expand':toggle(expandedCards,p.id);return repaint(node,p)
  case 'authors':toggle(authors,p.id);return repaint(node,p)
  case 'why':toggle(reasons,p.id);return repaint(node,p)
  case 'copy':await api('copy',{text:'https://arxiv.org/abs/'+p.id});return toast('Copied arXiv link.')
  case 'like':case 'dislike':case 'save':return withBusy(null,()=>mark(node,p,act))
  case 'preferences':return preferences()
  case 'subjects':return subjects()
  case 'addCat':if($('#category').value)staged.push($('#category').value);return chips()
  case 'removeCat':staged=staged.filter(c=>c!==v);return chips()
  case 'apply':case 'applySubjects':return withBusy(b,()=>configure(act==='applySubjects'))
  case 'rerank':return withBusy(null,async()=>{
   await api('rerank',{library,day:state.day});await load(library,state.day);toast('Ranking updated.')
  })
  case 'summarySettings':return setUpAI()
  case 'summary':case 'abstractOnly':return generateSummary(p,act==='abstractOnly')
  case 'clearAI':generated.delete(p.id);return repaint(node,p)
  case 'cancelSummary':
   if(pending){pending.cancelled=true;await api('cancelSummary')}
   return
 }
}
window.shortcut=act=>{if(!$('#dialog').open)action(act).catch(failure)}
document.addEventListener('click',e=>{
 const b=e.target.closest('button[data-act]')
 if(b&&!b.disabled)action(b.dataset.act,b).catch(failure)
 if(e.target===$('#dialog')&&!changing)$('#dialog').close()
})
document.addEventListener('change',e=>{
 if(e.target.id==='edition')load('daily',e.target.value).catch(failure)
 if(e.target.id==='researcher')withBusy(null,()=>selectResearcher('switch',{target:Number(e.target.value)})).catch(failure)
})
$('#query').addEventListener('input',()=>{render()})
document.addEventListener('keydown',e=>{
 if(e.metaKey||e.altKey||e.ctrlKey)return
 if($('#dialog').open){
  if(e.target.id==='days'&&e.key==='Enter')$('[data-act=fetchHistory]').click()
  if(e.target.id==='source'&&e.key==='Enter')$('[data-act=preview]').click()
  return
 }
 if(e.target.matches('input,select,textarea')){
  if(e.key==='Escape'){$('#query').value='';$('#query').blur();render()}
  return
 }
 const nodes=$('#list').children
 if(e.key==='/'){e.preventDefault();return window.shortcut('search')}
 if(!filtered.length)return
 if(e.key==='j'||e.key==='k'){
  if(e.key==='j'&&cursor+1===shown)appendBatch()
  nodes[cursor]?.classList.remove('focused')
  cursor=Math.min(nodes.length-1,Math.max(0,cursor+(e.key==='j'?1:-1)))
  nodes[cursor].classList.add('focused')
  nodes[cursor].scrollIntoView({block:'nearest'})
 }else if(e.key==='ArrowRight'||e.key==='ArrowLeft')$('#scroller').scrollBy(0,$('#scroller').clientHeight*(e.key==='ArrowRight' ? .9 : -.9))
 else if(nodes[cursor]){
  const act={s:'save',i:'like',x:'dislike',a:'expand',w:'why'}[e.key]
  if(act)nodes[cursor].querySelector(`[data-act=${act}]`).click()
 }
})
document.querySelectorAll('[data-icon]').forEach(n=>n.innerHTML=icon(n.dataset.icon))
$('#waves').innerHTML=Array.from({length:20},(_,i)=>`<path d="M-10 ${45+3.1*i} C68 ${14+5*i} 142 ${157-6*i} 232 ${57+2.7*i}" fill="none" stroke="#9e9aff" stroke-width=".75" opacity="${.35-i*.009}"/>`).join('')+
 '<circle cx="69" cy="58" r="3" fill="#b3afff"/><circle cx="151" cy="74" r="2" fill="#e2deff"/><circle cx="193" cy="97" r="2.5" fill="#7d83ee"/>'
load().then(()=>{if(state.due)sync(true)}).catch(e=>{
 $('#list').innerHTML=`<div class="empty"><h2>Couldn’t open Folio</h2><p>${esc(e.message)}</p></div>`
})
