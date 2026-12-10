import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const roles = [
  { id: "alien", image: "public/cards/alien.png" },
  { id: "ai_robot", image: "public/cards/ai_robot.png" },
  { id: "happiness_evangelist", image: "public/cards/happiness_evangelist.png" },
  { id: "berserker", image: "public/cards/berserker.png" },
  { id: "industrial_spy", image: "public/cards/industrial_spy.png" },
  { id: "balance_advocate", image: "public/cards/balance_advocate.png" },
  { id: "general_investor", image: "public/cards/general_investor.png" },
];
const roleLabels = {
  alien: ["외계인", "Alien"],
  ai_robot: ["AI 로봇", "AI Robot"],
  happiness_evangelist: ["행복전도사", "Happiness Evangelist"],
  berserker: ["광전사", "Berserker"],
  industrial_spy: ["산업스파이", "Industrial Spy"],
  balance_advocate: ["균형주의자", "Balance Advocate"],
  general_investor: ["일반 투자자", "General Investor"],
};

let rooms = [
  { id: "genesis", number: "01", name: "GENESIS", note: "THE BEGINNING", players: 18, tone: "lime" },
  { id: "nexus", number: "02", name: "NEXUS", note: "THE NETWORK", players: 26, tone: "cyan" },
  { id: "area51", number: "03", name: "AREA 51", note: "CLASSIFIED", players: 12, tone: "pink" },
  { id: "utopia", number: "04", name: "UTOPIA", note: "PERFECTLY FLAWED", players: 34, tone: "gold" },
  { id: "chaos", number: "05", name: "CHAOS", note: "EXPECT NOTHING", players: 9, tone: "pink" },
];

const stocks = [
  { ticker: "HUMN", nameKo: "인간대체연구소", nameEn: "Human Replacement Lab", price: 12400, change: 3.8 },
  { ticker: "HAPP", nameKo: "해피니스랩", nameEn: "Happiness Lab", price: 9800, change: 5.1 },
  { ticker: "CATX", nameKo: "고양이앤파트너스", nameEn: "Cats & Partners", price: 17600, change: -1.2 },
  { ticker: "TERRA", nameKo: "마지막나무", nameEn: "The Last Tree", price: 22400, change: 2.3 },
  { ticker: "DREAM", nameKo: "꿈나라홀딩스", nameEn: "Dreamland Holdings", price: 8100, change: -2.7 },
  { ticker: "BANK", nameKo: "내돈내놔은행", nameEn: "GiveMeMyMoney Bank", price: 15300, change: .9 },
];

const bills = [
  { titleKo: "주 4일 근무제를 도입한다", titleEn: "Adopt a four-day workweek", category: "WORK & ECONOMY", effects: ["경제", "노동", "행복"] },
  { titleKo: "고양이에게 투표권을 부여한다", titleEn: "Give cats the right to vote", category: "SOCIETY & LIFE", effects: ["사회", "고양이", "혼란"] },
  { titleKo: "전 국민 기본소득을 지급한다", titleEn: "Guarantee universal basic income", category: "WELFARE", effects: ["경제", "복지", "물가"] },
  { titleKo: "슬픔을 불법으로 지정한다", titleEn: "Make sadness illegal", category: "HAPPINESS & EMOTION", effects: ["행복", "감정", "윤리"] },
  { titleKo: "외계인 시민권을 인정한다", titleEn: "Recognize alien citizenship", category: "ALIENS & SPACE", effects: ["외계인", "사회", "기업"] },
];

const copy = {
  preview: ["FRONTEND PREVIEW", "FRONTEND PREVIEW"],
  language: ["언어", "Language"],
  home: ["시작", "Home"],
  world: ["세계 선택", "Worlds"],
  demo: ["시연 모드", "DEMO MODE"],
  tagline: ["부자가 돼. 세계를 바꿔. 아무도 믿지 마.", "Get Rich. Change the World. Trust No One."],
  heroEyebrow: ["주주들의 음모에 오신 걸 환영합니다", "WELCOME TO THE SHAREHOLDERS' CONSPIRACY"],
  heroLine1: ["세계를 움직이는", "The world is"],
  heroLine2: ["건 당신의 한 표.", "one vote away."],
  heroDescription: ["법안에 투표하고, 주식에 투자하고, 비밀 직업의 승리 조건을 이루세요. 이 시연에서는 전체 게임 화면 흐름을 미리 둘러볼 수 있어요.", "Vote on laws, invest in stocks, and pursue your secret role's objective. Preview the full game flow in this interactive frontend demo."],
  nickname: ["닉네임 (선택)", "Nickname (optional)"],
  nicknamePlaceholder: ["예: 월가의 유령", "e.g. Ghost of Wall Street"],
  chooseWorld: ["세계 입장", "CHOOSE YOUR WORLD"],
  playersOnline: ["플레이어 접속 중", "PLAYERS ONLINE"],
  start: ["게임 시작하기", "Enter MAD WORLD"],
  selectWorldTitle: ["어느 세계에 들어갈까요?", "Choose your world."],
  selectWorldSub: ["각 세계는 독립적으로 진행됩니다. 원하는 서버를 선택하세요.", "Each world runs independently. Select a server to join."],
  players: ["플레이어", "players"],
  join: ["입장", "JOIN"],
  occupancy: ["현재 인원", "OCCUPANCY"],
  back: ["돌아가기", "BACK"],
  lobbyTitle: ["모집 라운지", "RECRUITMENT LOUNGE"],
  lobbySub: ["비밀 직업은 경기마다 무작위로 배정됩니다.", "Secret roles are assigned randomly each match."],
  playersJoined: ["참가자", "PLAYERS JOINED"],
  minPlayers: ["최소 인원 15명", "15 players to start"],
  waitingTimer: ["모집 종료까지", "MATCH STARTS IN"],
  assignRole: ["내 직업 확인하기", "REVEAL MY ROLE"],
  roleTitle: ["당신만의 비밀", "YOUR SECRET ROLE"],
  roleSub: ["다른 플레이어에게 카드를 보여주지 마세요.", "Keep your card hidden from the other players."],
  drawRole: ["비밀 직업 뽑기", "DRAW SECRET ROLE"],
  cardReveal: ["당신의 직업이 공개되었습니다", "YOUR ROLE HAS BEEN REVEALED"],
  enterGame: ["세계에 입장", "ENTER THE WORLD"],
  yourMission: ["개인 승리 조건", "YOUR PRIVATE OBJECTIVE"],
  gameLabel: ["실시간 세계 시뮬레이션", "LIVE WORLD SIMULATION"],
  happiness: ["세계 행복도", "WORLD HAPPINESS"],
  happinessMood: ["세계 분위기", "WORLD MOOD"],
  cautious: ["불안한 낙관", "CAUTIOUS OPTIMISM"],
  activeBill: ["진행 중인 법안", "ACTIVE BILL"],
  voteEnds: ["투표 마감", "VOTE CLOSES"],
  predicted: ["예상 영향 방향", "PREDICTED IMPACT"],
  economy: ["경제", "ECONOMY"],
  workforce: ["노동", "WORKFORCE"],
  innovation: ["혁신", "INNOVATION"],
  stability: ["사회 안정", "SOCIAL STABILITY"],
  pass: ["전면 시행", "PASS"],
  compromise: ["절충안", "COMPROMISE"],
  reject: ["부결", "REJECT"],
  voteHint: ["투표 마감 전에는 득표율과 다른 플레이어의 선택이 공개되지 않습니다.", "Votes and results stay hidden until voting closes."],
  confirmVote: ["투표 제출", "SUBMIT VOTE"],
  nextBill: ["다음 법안", "NEXT BILL"],
  billResult: ["시연 결과가 반영됐어요.", "Demo result applied."],
  market: ["세계 시장", "WORLD MARKET"],
  ticker: ["관심 종목", "WATCHLIST"],
  assets: ["보유 자산", "YOUR ASSETS"],
  portfolio: ["총 자산", "TOTAL ASSETS"],
  cash: ["현금", "CASH"],
  trade: ["주식 거래", "TRADE STOCK"],
  buy: ["매수", "BUY"],
  sell: ["매도", "SELL"],
  quantity: ["수량", "SHARES"],
  owned: ["보유", "OWNED"],
  news: ["긴급 속보", "BREAKING NEWS"],
  newsText: ["주주들이 법안 표결을 앞두고 포지션을 바꾸고 있습니다.", "Investors reposition as the world braces for the vote."],
  demoNote: ["이 화면의 게임 데이터는 시연용 예시입니다. 실제 투표·주가·자산은 서버와 연결되지 않았습니다.", "All game data is mock data. Votes, prices, and assets are not connected to a server."],
  endMatch: ["결과 화면 보기", "VIEW RESULTS"],
  results: ["세계의 결산", "WORLD SETTLEMENT"],
  ending: ["행복한 혼돈", "HAPPY CHAOS"],
  finalHappiness: ["최종 행복도", "FINAL HAPPINESS"],
  decisiveBill: ["결정적 법안", "DECISIVE BILL"],
  leaderboard: ["최종 랭킹", "FINAL LEADERBOARD"],
  rank: ["순위", "RANK"],
  player: ["플레이어", "PLAYER"],
  role: ["직업", "ROLE"],
  finalAssets: ["최종 자산", "FINAL ASSETS"],
  returnHome: ["처음으로", "BACK TO HOME"],
  playAgain: ["다른 세계 선택", "CHOOSE ANOTHER WORLD"],
  currentPlayer: ["나", "YOU"],
  special: ["비밀 직업 공개", "ROLE REVEALED"],
  voteSelected: ["선택한 투표", "YOUR VOTE"],
  noVote: ["아직 선택 전", "NO VOTE SELECTED"],
  viewCode: ["기획 문서 보기", "VIEW GAME SPEC"],
};

const state = {
  screen: "home", lang: localStorage.getItem("mad-world-lang") === "en" ? "en" : "ko",
  nickname: "", roomId: "genesis", role: null, happiness: 50, cash: 1000000,
  holdings: {}, selectedStock: "HUMN", billIndex: 0, selectedVote: null,
  lobbyId: null, backendReady: false, backendMessage: "",
  userId: null, playerRoster: [], lobbyChannel: null,
  toast: "", toastTimer: null,
};
let supabase = null;

const t = (key) => copy[key]?.[state.lang === "ko" ? 0 : 1] ?? key;
const fmt = (value) => new Intl.NumberFormat(state.lang === "ko" ? "ko-KR" : "en-US").format(Math.round(value));
const safe = (value) => String(value).replace(/[&<>"']/g, (ch) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[ch]);
const currentRoom = () => rooms.find((room) => room.id === state.roomId) || rooms[0];
const roleImage = () => state.role ? roles.find((role) => role.id === state.role)?.image : "public/cards/card-back.png";
const roleLabel = (id) => roleLabels[id]?.[state.lang === "ko" ? 0 : 1] || (state.lang === "ko" ? "일반 투자자" : "General Investor");
const assetValue = () => state.cash + Object.entries(state.holdings).reduce((sum, [ticker, shares]) => sum + (stocks.find((stock) => stock.ticker === ticker)?.price || 0) * shares, 0);
const ownedShares = (ticker) => state.holdings[ticker] || 0;

function topbar() {
  return `<header class="topbar"><a href="#" class="brand" data-action="home"><span class="brand-mark"><i></i><i></i></span><span>MAD <b>WORLD</b></span></a><div class="topbar-right"><span class="preview-badge"><i class="pulse-dot"></i>${t("preview")}</span><nav class="main-nav"><button data-action="home">${t("home")}</button><button data-action="worlds">${t("world")}</button></nav><div class="language-switch" role="group" aria-label="${t("language")}"><button class="language-button ${state.lang === "ko" ? "is-active" : ""}" data-action="language" data-lang="ko" aria-pressed="${state.lang === "ko"}">한국어</button><button class="language-button ${state.lang === "en" ? "is-active" : ""}" data-action="language" data-lang="en" aria-pressed="${state.lang === "en"}">EN</button></div></div></header>`;
}

function homeScreen() {
  return `<main class="screen home-screen"><section class="home-copy"><div class="eyebrow"><span class="eyebrow-line"></span>${t("heroEyebrow")}</div><div class="title-lockup"><h1>MAD<br /><em>WORLD</em></h1><span class="title-index">001<br />—<br />∞</span></div><p class="home-tagline">${t("tagline")}</p><p class="home-description">${t("heroDescription")}</p><label class="nickname-label">${t("nickname")}<input id="nickname" maxlength="20" value="${safe(state.nickname)}" placeholder="${t("nicknamePlaceholder")}" autocomplete="nickname" /></label><button class="primary-button" data-action="worlds"><span>${t("chooseWorld")}</span><b>↗</b></button><div class="home-foot"><span><i class="pulse-dot"></i> 5 WORLDS ONLINE</span><span>15–50 ${t("players")}</span></div></section><section class="home-visual"><div class="orbit orbit-a"></div><div class="orbit orbit-b"></div><div class="home-card-glow"></div><div class="hero-card-stack"><img class="hero-card-back" src="public/cards/card-back.png" alt="" /><img class="hero-card-front" src="public/cards/alien.png" alt="${state.lang === "ko" ? "외계인 역할 카드 시안" : "Alien role card concept"}" /></div><div class="floating-chip chip-one">WORLD 01 <b>GENESIS</b></div><div class="floating-chip chip-two"><span>HAPPINESS INDEX</span><b>50 <i>↗</i></b></div><div class="visual-stamp">${t("demo")}<br />NO TRUST<br />NO MERCY</div></section></main>`;
}

function worldsScreen() {
  return `<main class="screen sub-screen"><div class="section-heading"><div class="eyebrow"><span class="eyebrow-line"></span>${t("chooseWorld")}</div><h1>${t("selectWorldTitle")}</h1><p>${t("selectWorldSub")}</p></div><div class="world-grid">${rooms.map((room) => `<article class="world-tile tone-${room.tone} ${state.roomId === room.id ? "selected" : ""}"><button class="world-tile-button" data-action="join-room" data-room="${room.id}" aria-label="${room.name} ${t("join")}"><span class="tile-top"><span>WORLD ${room.number}</span><span class="tile-signal"><i class="pulse-dot"></i> ${t("playersOnline")}</span></span><span class="tile-name">${room.name}</span><span class="tile-note">${room.note}</span><span class="tile-bottom"><span><small>${t("occupancy")}</small><b>${room.players}<i> / 50</i></b></span><span class="tile-arrow">↗</span></span></button></article>`).join("")}</div><button class="text-button" data-action="home">← ${t("back")}</button></main>`;
}

function lobbyScreen() {
  const room = currentRoom();
  const avatars = ["M", "07", "K", "BOT", "R", "BOT", "J", "S", "BOT", "Y", "BOT", "A"];
  const roster = state.backendReady
    ? state.playerRoster.map((player, i) => ({ name: player.nickname, you: player.user_id === state.userId, index: i }))
    : avatars.map((avatar, i) => ({ name: i === 0 ? (state.nickname || "Player_07") : avatar === "BOT" ? `BOT_${String(i).padStart(2, "0")}` : ["OrbitFox", "MISO", "NightTrade", "ZeroDay", "BlueChip", "MoonCat", "K-Whale", "PixelBear", "Nova", "QuietRich"][i % 10], you: i === 0, index: i }));
  const count = state.backendReady ? roster.length : 18;
  return `<main class="screen sub-screen"><div class="lobby-header"><div><div class="eyebrow"><span class="eyebrow-line"></span>${t("lobbyTitle")}</div><h1>WORLD ${room.number}: <em>${room.name}</em></h1><p>${t("lobbySub")}</p></div><div class="lobby-count"><strong>${count}<span>/50</span></strong><small>${t("playersJoined")}</small></div></div><div class="lobby-panel"><div class="panel-heading"><span>${t("playersJoined")}</span><span class="mono">${state.backendReady ? "SUPABASE REALTIME" : `${t("minPlayers")} · <b class="lime">00:24</b>`}</span></div><div class="player-grid">${roster.map((player) => `<div class="player-pill ${player.you ? "you" : ""}"><span class="avatar avatar-${player.index % 5}">${safe(player.name.slice(0, 3))}</span><span>${safe(player.name)}</span>${player.you ? `<i>${t("currentPlayer")}</i>` : ""}</div>`).join("")}</div></div><div class="lobby-bottom"><div class="recruitment-clock"><span class="clock-ring">00:24</span><span><small>${t("waitingTimer")}</small><b>${t("minPlayers")}</b></span></div><button class="primary-button" data-action="role-screen"><span>${t("assignRole")}</span><b>↗</b></button></div><button class="text-button" data-action="worlds">← ${t("back")}</button></main>`;
}

function roleScreen() {
  return `<main class="screen role-screen"><div class="role-copy"><div class="eyebrow"><span class="eyebrow-line"></span>${t("roleTitle")}</div><h1>${state.role ? t("cardReveal") : (state.lang === "ko" ? "당신의 목적은<br /><em>아직 비밀입니다.</em>" : "Your objective<br /><em>is still secret.</em>")}</h1><p>${t("roleSub")}</p><div class="role-lock-note"><span class="lock-icon">⌑</span><span>${state.lang === "ko" ? "직업과 승리 조건은 본인에게만 표시됩니다." : "Your role and victory condition are private."}</span></div><button class="primary-button" data-action="${state.role ? "enter-game" : "draw-role"}"><span>${state.role ? t("enterGame") : t("drawRole")}</span><b>↗</b></button><button class="text-button" data-action="lobby">← ${t("back")}</button></div><div class="role-card-stage"><div class="card-aura"></div><div class="role-card ${state.role ? "revealed" : ""}"><img src="${roleImage()}" alt="${state.role ? t("cardReveal") : ""}" /></div><div class="card-caption">${state.role ? t("cardReveal") : (state.lang === "ko" ? "카드 뒷면" : "CARD FACE DOWN")}</div></div></main>`;
}

function gameScreen() {
  const room = currentRoom();
  const bill = bills[state.billIndex % bills.length];
  const percentage = Math.max(0, Math.min(100, (state.happiness + 150) / 3));
  const selected = stocks.find((stock) => stock.ticker === state.selectedStock) || stocks[0];
  const votes = ["pass", "compromise", "reject"];
  const voteIcons = ["✓", "↔", "×"];
  return `<main class="screen game-screen"><div class="game-topline"><span><i class="pulse-dot"></i> WORLD ${room.number}: ${room.name}</span><span>${t("gameLabel")}</span><span class="mono">04:32 <i class="lime">●</i></span></div><div class="game-layout"><aside class="happiness-panel panel"><div class="panel-title">${t("happiness")} <span>ⓘ</span></div><div class="happiness-gauge"><div class="gauge-arc" style="--happiness:${percentage}%"></div><div class="gauge-center"><strong>${state.happiness}</strong><small> / 150</small><span class="mood-face">${state.happiness >= 60 ? "☻" : "◉"}</span></div></div><div class="mood-block"><span class="mood-label"><i class="pulse-dot"></i>${t("happinessMood")}</span><strong>${t("cautious")}</strong><p>${state.lang === "ko" ? "시장은 들떠 있지만, 모두가 같은 미래를 보고 있지는 않습니다." : "Markets are upbeat, but nobody agrees on what comes next."}</p></div><div class="impact-list">${[t("economy"), t("workforce"), t("innovation"), t("stability")].map((label, i) => `<div><span>${label}</span><b><i style="width:${[62, 78, 47, 69][i]}%"></i></b></div>`).join("")}</div></aside><section class="center-column"><div class="bill-panel panel"><div class="bill-top"><div class="panel-title"><span class="scale-icon">⚖</span>${t("activeBill")} <small>#${String(state.billIndex + 1).padStart(2, "0")}</small></div><div class="vote-clock"><span>◷ ${t("voteEnds")}</span><b>00:05</b></div></div><div class="bill-content"><div class="bill-category">${bill.category}</div><h2>${state.lang === "ko" ? bill.titleKo : bill.titleEn}</h2><p>${state.lang === "ko" ? "이 법안은 사회와 시장에 예측할 수 없는 파장을 일으킬 수 있습니다." : "This bill could send unpredictable ripples through society and the markets."}</p></div><div class="predicted-row"><span>${t("predicted")}</span>${bill.effects.map((effect, i) => `<b>${effect}<i class="${i === 1 ? "down" : "up"}">${i === 1 ? "↘" : "↗"}</i></b>`).join("")}</div><div class="vote-options">${votes.map((vote, i) => `<button class="vote-option ${vote} ${state.selectedVote === vote ? "selected" : ""}" data-action="vote" data-vote="${vote}" ${state.selectedVote ? "disabled" : ""}><span>${voteIcons[i]}</span>${t(vote)}</button>`).join("")}</div><div class="bill-footer"><span>${state.selectedVote ? `${t("voteSelected")}: ${t(state.selectedVote)}` : t("voteHint")}</span><button class="small-action" data-action="${state.selectedVote ? "next-bill" : "vote"}" ${state.selectedVote ? "" : "disabled"}>${state.selectedVote ? (state.billIndex >= 45 ? t("endMatch") : t("nextBill")) : t("confirmVote")} ↗</button></div></div><div class="market-panel panel"><div class="market-heading"><div class="panel-title">▮ ${t("market")} <i class="live-chip">LIVE</i></div><div class="chart-range">1H&nbsp;&nbsp; 4H&nbsp;&nbsp; <b>1D</b>&nbsp;&nbsp; 1W</div></div><div class="chart-wrap"><div class="chart-grid"></div><svg class="chart" viewBox="0 0 800 140" preserveAspectRatio="none" aria-label="Market trend"><defs><linearGradient id="chartFill" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#c7ff36" stop-opacity=".32"/><stop offset="1" stop-color="#c7ff36" stop-opacity="0"/></linearGradient></defs><path d="M0 100 C25 92 33 110 59 88 S92 96 117 82 148 108 177 85 205 89 235 63 270 95 304 74 341 90 372 60 408 78 444 57 474 88 510 70 545 38 578 63 611 52 642 69 673 35 709 54 740 20 774 42 800 16 L800 140 L0 140 Z" fill="url(#chartFill)"/><path d="M0 100 C25 92 33 110 59 88 S92 96 117 82 148 108 177 85 205 89 235 63 270 95 304 74 341 90 372 60 408 78 444 57 474 88 510 70 545 38 578 63 611 52 642 69 673 35 709 54 740 20 774 42 800 16" fill="none" stroke="#c7ff36" stroke-width="3" vector-effect="non-scaling-stroke"/></svg></div><div class="stock-ticker"><span>${t("ticker")}</span>${stocks.slice(0, 5).map((stock) => `<button data-action="select-stock" data-stock="${stock.ticker}" class="${state.selectedStock === stock.ticker ? "active" : ""}">${stock.ticker}<i class="${stock.change >= 0 ? "up-text" : "down-text"}">${stock.change >= 0 ? "▲" : "▼"}</i></button>`).join("")}</div></div></section><aside class="right-column"><div class="assets-panel panel"><div class="panel-title">${t("assets")}</div><small>${t("portfolio")}</small><strong class="asset-value">₵${fmt(assetValue())}</strong><div class="asset-up">▲ ${state.lang === "ko" ? "오늘 상승" : "UP TODAY"}</div><div class="trade-divider"></div><div class="panel-title trade-title">${t("trade")}</div><div class="trade-selected"><b>${selected.ticker}</b><span>${state.lang === "ko" ? selected.nameKo : selected.nameEn}</span></div><div class="stock-price">₵${fmt(selected.price)} <i class="${selected.change >= 0 ? "up-text" : "down-text"}">${selected.change >= 0 ? "+" : ""}${selected.change}%</i></div><div class="share-quantity"><span>${t("quantity")}</span><b>10</b><span>${t("owned")} ${ownedShares(selected.ticker)}</span></div><div class="trade-buttons"><button data-action="buy">${t("buy")}</button><button data-action="sell">${t("sell")}</button></div><div class="cash-line"><span>${t("cash")}</span><b>₵${fmt(state.cash)}</b></div></div><div class="role-mini panel"><span class="lock-icon">⌑</span><div><small>${t("special")}</small><b>${state.role ? roleLabel(state.role) : "—"}</b></div></div></aside></div><div class="breaking-news"><span>${t("news")}</span><b>${t("newsText")}</b><button data-action="results">${t("endMatch")} ↗</button></div><p class="demo-notice">ⓘ ${t("demoNote")}</p></main>`;
}

function resultsScreen() {
  const room = currentRoom();
  const playerName = state.nickname || "Player_07";
  const roleName = roleLabel(state.role || "general_investor");
  const rows = [
    { rank: 1, name: "OrbitFox", role: "HAPPINESS EVANGELIST", assets: 2480500, tone: "winner" },
    { rank: 2, name: playerName, role: roleName, assets: assetValue(), tone: "you" },
    { rank: 3, name: "BOT_04", role: "AI ROBOT", assets: 1312800, tone: "bot" },
    { rank: 4, name: "MISO", role: "INDUSTRIAL SPY", assets: 1104300, tone: "" },
  ];
  return `<main class="screen results-screen"><div class="results-hero"><div class="eyebrow"><span class="eyebrow-line"></span>${t("results")} · WORLD ${room.number}</div><h1>${t("ending")}</h1><p>${state.lang === "ko" ? "혼돈 속에서 세계는 뜻밖의 균형을 찾았습니다." : "Against all odds, the world found an unexpected balance."}</p></div><div class="results-summary"><div class="summary-card"><small>${t("finalHappiness")}</small><strong>${state.happiness}</strong><span>${state.lang === "ko" ? "안정 구간" : "STABLE RANGE"}</span></div><div class="summary-card"><small>${t("decisiveBill")}</small><strong class="summary-bill">${state.lang === "ko" ? bills[(state.billIndex + bills.length - 1) % bills.length].titleKo : bills[(state.billIndex + bills.length - 1) % bills.length].titleEn}</strong><span>#${String(state.billIndex + 1).padStart(2, "0")} · ${t("pass")}</span></div><div class="summary-card"><small>${t("yourMission")}</small><strong class="mission-result">${state.lang === "ko" ? "임무 진행 중" : "MISSION IN PROGRESS"}</strong><span>${roleName}</span></div></div><section class="leaderboard panel"><div class="leaderboard-heading"><div><div class="eyebrow">${t("leaderboard")}</div><h2>WORLD ${room.number}: ${room.name}</h2></div><span>18 ${t("players")}</span></div><div class="leaderboard-table"><div class="leader-row table-head"><span>${t("rank")}</span><span>${t("player")}</span><span>${t("role")}</span><span>${t("finalAssets")}</span></div>${rows.map((row) => `<div class="leader-row ${row.tone}"><span class="rank-number">${String(row.rank).padStart(2, "0")}</span><span>${safe(row.name)}${row.name === playerName ? ` <i>${t("currentPlayer")}</i>` : ""}</span><span>${row.role}</span><b>₵${fmt(row.assets)}</b></div>`).join("")}</div><div class="title-awards"><span>🏆 ${state.lang === "ko" ? "월스트리트의 왕" : "WALL STREET KING"}</span><span>✦ ${state.lang === "ko" ? "인류의 구원자" : "SAVIOR OF HUMANITY"}</span><span>◈ ${state.lang === "ko" ? "완벽한 위장" : "PERFECT DISGUISE"}</span></div></section><div class="result-actions"><button class="primary-button" data-action="worlds"><span>${t("playAgain")}</span><b>↗</b></button><button class="secondary-button" data-action="home">${t("returnHome")}</button></div><p class="demo-notice">ⓘ ${t("demoNote")}</p></main>`;
}

function render() {
  const screens = { home: homeScreen, worlds: worldsScreen, lobby: lobbyScreen, role: roleScreen, game: gameScreen, results: resultsScreen };
  const app = document.getElementById("app");
  app.innerHTML = `${topbar()}${(screens[state.screen] || homeScreen)()}<footer class="footer"><span>© MAD WORLD</span><span>${t("tagline")}</span><span>${state.backendReady ? "SUPABASE LIVE · 5 WORLDS" : "PREVIEW MODE"}</span></footer>${state.toast ? `<div class="toast">${state.toast}</div>` : ""}`;
  bindActions(app);
}

async function initBackend() {
  try {
    const response = await fetch("/api/config", { cache: "no-store" });
    if (!response.ok) return;
    const config = await response.json();
    if (!config.supabaseUrl || !config.supabasePublishableKey) return;
    supabase = createClient(config.supabaseUrl, config.supabasePublishableKey);
    const { data: { session } } = await supabase.auth.getSession();
    if (!session) {
      const { data, error } = await supabase.auth.signInAnonymously();
      if (error) throw error;
      state.userId = data.user?.id || null;
    } else {
      state.userId = session.user?.id || null;
    }
    const { data: servers, error: serverError } = await supabase.from("mad_world_servers").select("slug,name,capacity");
    if (serverError) throw serverError;
    if (servers?.length === 5) {
      rooms = rooms.map((room) => {
        const server = servers.find((item) => item.slug === room.id);
        return server ? { ...room, name: server.name, capacity: server.capacity } : room;
      });
    }
    state.backendReady = true;
    state.backendMessage = "";
    render();
  } catch (error) {
    state.backendReady = false;
    state.backendMessage = error?.message || "Supabase connection unavailable";
    console.warn("MAD WORLD backend is unavailable:", state.backendMessage);
  }
}

async function joinRoom(serverSlug) {
  const room = rooms.find((item) => item.id === serverSlug) || rooms[0];
  state.nickname = document.getElementById("nickname")?.value.trim() || state.nickname || "Player_07";
  if (supabase && state.backendReady) {
    const { data, error } = await supabase.rpc("mad_world_join", {
      p_server_slug: serverSlug,
      p_nickname: state.nickname,
    });
    if (error) { flash(error.message); return; }
    const joined = Array.isArray(data) ? data[0] : data;
    state.lobbyId = joined?.lobby_id || null;
    state.playerRoster = [];
  } else {
    state.lobbyId = null;
  }
  state.roomId = room.id;
  state.role = null;
  state.happiness = 50;
  state.cash = 1000000;
  state.holdings = {};
  state.selectedStock = "HUMN";
  state.billIndex = 0;
  state.selectedVote = null;
  state.screen = "lobby";
  if (supabase && state.backendReady && state.lobbyId) {
    await refreshRoster();
    if (state.lobbyChannel) await supabase.removeChannel(state.lobbyChannel);
    state.lobbyChannel = supabase.channel(`mad-world-lobby-${state.lobbyId}`)
      .on("postgres_changes", { event: "*", schema: "public", table: "mad_world_players", filter: `lobby_id=eq.${state.lobbyId}` }, () => { void refreshRoster(); })
      .subscribe();
  }
  render();
}

async function refreshRoster() {
  if (!supabase || !state.lobbyId) return;
  const { data, error } = await supabase.from("mad_world_players")
    .select("user_id,nickname,joined_at").eq("lobby_id", state.lobbyId).order("joined_at");
  if (!error) {
    state.playerRoster = data || [];
    if (state.screen === "lobby") render();
  }
}

async function drawRole() {
  if (supabase && state.backendReady && state.lobbyId) {
    const { data, error } = await supabase.rpc("mad_world_draw_role", { p_lobby_id: state.lobbyId });
    if (error) { flash(error.message); return; }
    state.role = data;
  } else {
    state.role = roles[Math.floor(Math.random() * roles.length)].id;
  }
  render();
}

async function submitVote(choice) {
  if (state.selectedVote) return;
  if (supabase && state.backendReady && state.lobbyId) {
    const { error } = await supabase.rpc("mad_world_submit_vote", {
      p_lobby_id: state.lobbyId,
      p_round: state.billIndex + 1,
      p_choice: choice,
    });
    if (error) { flash(error.message); return; }
  }
  state.selectedVote = choice;
  const delta = { pass: 6, compromise: 1, reject: -5 }[choice];
  state.happiness = Math.max(-150, Math.min(150, state.happiness + delta));
  render();
}

function flash(message) {
  state.toast = message;
  render();
  window.clearTimeout(state.toastTimer);
  state.toastTimer = window.setTimeout(() => { state.toast = ""; render(); }, 1800);
}

function bindActions(root) {
  root.querySelectorAll("[data-action]").forEach((button) => button.addEventListener("click", (event) => {
    const el = event.currentTarget;
    const action = el.dataset.action;
    if (action === "language") { state.lang = el.dataset.lang; localStorage.setItem("mad-world-lang", state.lang); render(); return; }
    if (action === "home") { state.screen = "home"; render(); return; }
    if (action === "worlds") { const input = document.getElementById("nickname"); if (input) state.nickname = input.value.trim(); state.screen = "worlds"; render(); return; }
    if (action === "join-room") { void joinRoom(el.dataset.room); return; }
    if (action === "lobby") { state.screen = "lobby"; render(); return; }
    if (action === "role-screen") { state.screen = "role"; render(); return; }
    if (action === "draw-role") { void drawRole(); return; }
    if (action === "enter-game") { state.screen = "game"; render(); return; }
    if (action === "vote") { void submitVote(el.dataset.vote); return; }
    if (action === "next-bill") { if (state.billIndex >= 45) { state.screen = "results"; } else { state.billIndex += 1; state.selectedVote = null; } render(); return; }
    if (action === "select-stock") { state.selectedStock = el.dataset.stock; render(); return; }
    if (action === "buy") {
      const stock = stocks.find((item) => item.ticker === state.selectedStock);
      const cost = stock.price * 10;
      if (state.cash < cost) { flash(state.lang === "ko" ? "현금이 부족합니다." : "Not enough cash."); return; }
      state.cash -= cost; state.holdings[stock.ticker] = ownedShares(stock.ticker) + 10; render(); return;
    }
    if (action === "sell") {
      const stock = stocks.find((item) => item.ticker === state.selectedStock);
      if (ownedShares(stock.ticker) < 10) { flash(state.lang === "ko" ? "매도할 주식이 부족합니다." : "Not enough shares to sell."); return; }
      state.cash += stock.price * 10; state.holdings[stock.ticker] -= 10; render(); return;
    }
    if (action === "results") { state.screen = "results"; render(); return; }
  }));
}

render();
void initBackend();
