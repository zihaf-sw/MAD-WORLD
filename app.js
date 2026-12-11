const supabaseModule = "https://esm.sh/@supabase/supabase-js@2.120.0";

// Electric City, parts 1 and 2, by Tsorthan Grove (CC0).
const musicTracks = {
  calm: "/public/audio/electric-city-part-1.mp3",
  finale: "/public/audio/electric-city-part-2.mp3",
};
const musicPreferenceKey = "mad-world-music";
const music = new Audio();
music.loop = true;
music.preload = "none";
music.volume = 0.3;
let musicEnabled = localStorage.getItem(musicPreferenceKey) === "on";
let resumeMusicOnClick = false;
let musicRequest = 0;
let liveTally = null;
let tallyRequest = null;
let nextTallyAt = 0;
let abilityRequest = null;
const chat = { lobbyId: null, open: false, messages: [], seen: 0, rendered: null,
  nextFetch: 0, fetching: false, sending: false, draft: "" };

const roles = [
  "alien",
  "ai_robot",
  "happiness_evangelist",
  "berserker",
  "industrial_spy",
  "balance_advocate",
  "general_investor",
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
  { id: "genesis", number: "01", name: "GENESIS", note: "THE BEGINNING", players: 0, tone: "lime" },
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
  { titleKo: '주 4일 근무제를 도입한다', titleEn: 'Adopt a four-day workweek', category: 'WORK & ECONOMY' },
  { titleKo: '최저임금을 20% 인상한다', titleEn: 'Raise the minimum wage by 20%', category: 'WORK & ECONOMY' },
  { titleKo: '대중교통을 무료화한다', titleEn: 'Make public transit free', category: 'PUBLIC SERVICES' },
  { titleKo: '전 국민 기본소득을 지급한다', titleEn: 'Introduce universal basic income', category: 'WELFARE' },
  { titleKo: '친환경 기업에 세금을 감면한다', titleEn: 'Cut taxes for green businesses', category: 'ENVIRONMENT' },
  { titleKo: '월요일을 달력에서 없앤다', titleEn: 'Remove Mondays from the calendar', category: 'WORK & LIFE' },
  { titleKo: '고양이에게 투표권을 준다', titleEn: 'Give cats the right to vote', category: 'SOCIETY & LIFE' },
  { titleKo: '외계인에게 시민권을 부여한다', titleEn: 'Grant citizenship to aliens', category: 'ALIENS & SPACE' },
  { titleKo: '인간의 광합성을 허용한다', titleEn: 'Legalize human photosynthesis', category: 'SCIENCE' },
  { titleKo: '슬픔을 불법으로 지정한다', titleEn: 'Make sadness illegal', category: 'HAPPINESS & ETHICS' },
  { titleKo: '꿈속 광고를 허용한다', titleEn: 'Allow advertisements in dreams', category: 'TECHNOLOGY' },
  { titleKo: 'AI에게 노동조합 가입을 허용한다', titleEn: 'Let AI join labor unions', category: 'AI & ROBOTICS' },
  { titleKo: '주 1회 재택근무를 의무화한다', titleEn: 'Require one remote-work day per week', category: 'WORK & ECONOMY' },
  { titleKo: '대기업 임원 급여에 상한을 둔다', titleEn: 'Cap executive compensation', category: 'CORPORATE POLICY' },
  { titleKo: '공공 와이파이를 전국에 설치한다', titleEn: 'Provide nationwide public Wi-Fi', category: 'PUBLIC SERVICES' },
  { titleKo: '도시의 빈 건물을 주택으로 전환한다', titleEn: 'Convert vacant buildings into homes', category: 'HOUSING' },
  { titleKo: '음식물 쓰레기 배출에 요금을 부과한다', titleEn: 'Charge fees for food waste', category: 'ENVIRONMENT' },
  { titleKo: '모든 학교에 점심을 무상 제공한다', titleEn: 'Provide free lunch at every school', category: 'EDUCATION' },
  { titleKo: '로봇의 안전 기준을 강화한다', titleEn: 'Strengthen robot safety standards', category: 'AI & ROBOTICS' },
  { titleKo: '주식 거래세를 인하한다', titleEn: 'Lower the stock transaction tax', category: 'MARKETS' },
  { titleKo: '기업의 탄소 배출량을 공개한다', titleEn: 'Publish corporate carbon emissions', category: 'ENVIRONMENT' },
  { titleKo: '주 4일 학교제를 시범 운영한다', titleEn: 'Pilot a four-day school week', category: 'EDUCATION' },
  { titleKo: '국가가 반려동물 보험을 지원한다', titleEn: 'Subsidize pet insurance', category: 'WELFARE' },
  { titleKo: '초과 근무를 주 8시간으로 제한한다', titleEn: 'Limit overtime to eight hours a week', category: 'WORK & ECONOMY' },
  { titleKo: '달 탐사에 민간 기업을 참여시킨다', titleEn: 'Open lunar missions to private firms', category: 'ALIENS & SPACE' },
  { titleKo: '동물 실험을 단계적으로 중단한다', titleEn: 'Phase out animal testing', category: 'ETHICS' },
  { titleKo: '주택 임대료 인상률을 제한한다', titleEn: 'Limit annual rent increases', category: 'HOUSING' },
  { titleKo: '기본 의료 서비스를 무료로 제공한다', titleEn: 'Make basic healthcare free', category: 'WELFARE' },
  { titleKo: '도심 차량 없는 구역을 확대한다', titleEn: 'Expand car-free city zones', category: 'TRANSPORT' },
  { titleKo: '기업의 개인정보 판매를 금지한다', titleEn: 'Ban the sale of personal data', category: 'TECHNOLOGY' },
  { titleKo: 'AI 생성물에 표시를 의무화한다', titleEn: 'Require labels on AI-generated media', category: 'AI & ROBOTICS' },
  { titleKo: '도서관을 24시간 운영한다', titleEn: 'Keep public libraries open 24 hours', category: 'PUBLIC SERVICES' },
  { titleKo: '학교에서 금융 교육을 의무화한다', titleEn: 'Require financial literacy at school', category: 'EDUCATION' },
  { titleKo: '일회용 포장재에 추가 부담금을 부과한다', titleEn: 'Add a fee to single-use packaging', category: 'ENVIRONMENT' },
  { titleKo: '은행 예금 금리를 공개한다', titleEn: 'Publish bank deposit rates', category: 'MARKETS' },
  { titleKo: '전기차 충전소를 모든 동네에 설치한다', titleEn: 'Install EV chargers in every neighborhood', category: 'ENERGY' },
  { titleKo: '노동자의 알고리즘 평가를 공개한다', titleEn: 'Disclose worker-rating algorithms', category: 'WORK & ETHICS' },
  { titleKo: '외계 생명체와의 교신 기록을 공개한다', titleEn: 'Release records of alien contact', category: 'ALIENS & SPACE' },
  { titleKo: '대중문화 예산을 두 배로 늘린다', titleEn: 'Double public arts funding', category: 'CULTURE' },
  { titleKo: '주식 공매도 규정을 강화한다', titleEn: 'Tighten short-selling rules', category: 'MARKETS' },
  { titleKo: '전력 사용량이 많은 기업에 누진 요금을 적용한다', titleEn: 'Use progressive power rates for heavy industry', category: 'ENERGY' },
  { titleKo: '유급 돌봄 휴가를 확대한다', titleEn: 'Expand paid caregiving leave', category: 'WELFARE' },
  { titleKo: '고양이 친화적 사무실을 인증한다', titleEn: 'Certify cat-friendly workplaces', category: 'WORK & LIFE' },
  { titleKo: '모든 신도시에 공원을 조성한다', titleEn: 'Build a park in every new district', category: 'ENVIRONMENT' },
  { titleKo: '기업 이사회에 노동자 대표를 포함한다', titleEn: 'Add worker representatives to corporate boards', category: 'CORPORATE POLICY' },
  { titleKo: '최종 법안: 세계의 미래를 선택한다', titleEn: 'Final bill: Choose the world’s future', category: 'FINAL DECISION' }
];

const copy = {
  preview: ["서버 연결 중…", "CONNECTING TO SERVER"],
  language: ["언어", "Language"],
  music: ["배경 음악", "Music"],
  musicOn: ["켜짐", "On"],
  musicOff: ["꺼짐", "Off"],
  musicPlay: ["재생", "Play"],
  home: ["시작", "Home"],
  world: ["세계 선택", "Worlds"],
  demo: ["온라인 서버", "LIVE SERVER"],
  tagline: ["부자가 돼. 세계를 바꿔. 아무도 믿지 마.", "Get Rich. Change the World. Trust No One."],
  heroEyebrow: ["주주들의 음모에 오신 걸 환영합니다", "WELCOME TO THE SHAREHOLDERS' CONSPIRACY"],
  heroLine1: ["세계를 움직이는", "The world is"],
  heroLine2: ["건 당신의 한 표.", "one vote away."],
  heroDescription: ["법안에 투표하고, 주식에 투자하고, 비밀 직업의 승리 조건을 이루세요. 한 서버에 입장해 다른 플레이어와 실시간으로 플레이하세요.", "Vote on laws, invest in stocks, and pursue your secret role's objective. Join one world and play live with other players."],
  nickname: ["닉네임 (선택)", "Nickname (optional)"],
  nicknamePlaceholder: ["예: 월가의 유령", "e.g. Ghost of Wall Street"],
  chooseWorld: ["세계 입장", "CHOOSE YOUR WORLD"],
  playersOnline: ["참가 현황", "PARTICIPANTS"],
  humanPlayers: ["접속 중인 사람", "Players online"],
  botPlayers: ["봇", "Bots"],
  worldChecking: ["서버 상태 확인 중", "Checking world status"],
  worldEmpty: ["첫 참가자 대기 중", "Waiting for the first player"],
  worldRecruiting: ["모집 종료까지", "Recruitment ends in"],
  worldStarting: ["경기 시작 중", "Starting match"],
  worldRunning: ["경기 종료까지", "Match ends in"],
  matchLocked: ["진행 중 · 새 참가 불가", "In progress · Joining closed"],
  resumeMatch: ["이 경기 재접속", "Reconnect to match"],
  joinMatch: ["입장", "Join"],
  matchCancelled: ["모집 중인 참가자가 없어 경기가 시작되지 않았어요.", "Recruitment ended with no active players."],
  playNewMatch: ["다시 플레이", "PLAY AGAIN"],
  botRecruitment: ["30초 후 부족한 자리는 봇으로 채워 15명으로 시작합니다.", "After 30 seconds, bots fill any open spots needed to reach 15."],
  start: ["게임 시작하기", "Enter MAD WORLD"],
  selectWorldTitle: ["어느 세계에 들어갈까요?", "Choose your world."],
  selectWorldSub: ["모집 중인 경기에 참가할 수 있어요.", "You can join while a match is recruiting."],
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
  waitingForMatch: ["모집 중", "WAITING FOR MATCH"],
  checkingMatchStart: ["경기 시작 확인 중", "Confirming match start"],
  checkingMatchResult: ["경기 결과 확인 중", "Checking match results"],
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
  voteHint: ["개별 투표는 비공개예요. 마감 전까지 선택을 바꿀 수 있어요.", "Individual ballots are private. You can change your vote until voting closes."],
  liveTally: ["실시간 판세", "Live vote"],
  noVotesYet: ["아직 집계된 표 없음", "No votes counted yet"],
  voteLead: ["우세", "leading"],
  voteTie: ["동률", "Tied"],
  settledTie: ["동률 · 추첨 결정", "Tie · decided by draw"],
  voteMargin: ["표 차", "vote margin"],
  marketOutlook: ["주가 예고", "Market outlook"],
  nextBillOutlook: ["다음 법안", "Next bill"],
  portfolioImpact: ["내 자산 영향", "Impact on your assets"],
  missionPassed: ["미션 성공", "Mission complete"],
  missionFailed: ["미션 실패", "Mission failed"],
  secretTarget: ["비밀 목표", "Secret target"],
  happinessOutlook: ["행복도 예상", "Happiness outlook"],
  abilityTitle: ["내 특수 능력", "My special ability"],
  abilityUse: ["능력 사용", "Use ability"],
  abilityUsed: ["사용 완료", "Used"],
  abilityNews: ["특수 능력 발동", "An ability was used"],
  abilityOnce: ["경기당 한 번 사용할 수 있어요.", "Use once per match."],
  abilityNext: ["다음 경기부터 사용할 수 있어요.", "Abilities unlock in the next match."],
  abilityNone: ["일반 투자자에게는 별도 특수 능력이 없어요.", "General Investors have no special ability."],
  abilityDraw: ["비밀 직업을 확인하면 능력을 볼 수 있어요.", "Reveal your role to see its ability."],
  abilityNoEffect: ["지금은 행복도를 더 조정할 수 없어요. 능력은 남아 있어요.", "No change is possible right now. Your ability is still available."],
  abilityNoIntel: ["남은 법안에는 목표 종목의 악재가 없어요. 능력은 소모되지 않았어요.", "No adverse vote remains for your target. Your ability was not consumed."],
  abilityTargets: ["현재", "Current"],
  privateIntel: ["비밀 악재 정보", "Private warning"],
  chatTitle: ["법안 토론", "Debate"],
  chatEmpty: ["아직 메시지가 없어요.", "No messages yet."],
  chatPlaceholder: ["어느 쪽이 유리해 보여요?", "Which side looks better?"],
  chatSend: ["보내기", "Send"],
  chatWait: ["잠깐 기다렸다가 보내 주세요.", "Wait a moment before sending another message."],
  confirmVote: ["투표 제출", "SUBMIT VOTE"],
  nextBill: ["다음 법안", "NEXT BILL"],
  billResult: ["시연 결과가 반영됐어요.", "Demo result applied."],
  market: ["세계 시장", "WORLD MARKET"],
  ticker: ["관심 종목", "WATCHLIST"],
  assets: ["보유 자산", "YOUR ASSETS"],
  portfolio: ["총 자산", "TOTAL ASSETS"],
  initialInvestment: ["초기 투자", "Initial investment"],
  openingBellHelp: [
    "첫 법안이 나오기 전에 종목을 골라 주식을 거래할 수 있어요.",
    "Choose a stock and place your first trade before the first bill opens.",
  ],
  quickQuantity: ["빠른 주문 수량", "Quick order quantity"],
  lastBillChange: ["직전 법안 대비", "Since last bill"],
  finalSettlement: ["마지막 투표 종료", "Voting is complete"],
  finalCountdown: ["결과 발표까지", "Results in"],
  finalSettlementHelp: [
    "경기 종료 전까지 거래할 수 있어요. 종료되면 남은 현금과 보유 주식의 최종 가치를 합산해 순위를 정합니다.",
    "You can trade until the match ends. Final rankings use your remaining cash plus the final value of your shares.",
  ],
  recruitmentStartsIn: ["모집 종료까지", "Recruitment ends in"],
  matchInProgress: ["경기 진행 중", "Match in progress"],
  ballotSettling: ["투표 집계 중", "Counting votes"],
  ballotSubmitting: ["투표 제출 중…", "Submitting vote…"],
  ballotClosed: ["이 법안의 투표가 마감됐어요.", "Voting for this bill has closed."],
  changeVoteHint: ["마감 전까지 변경할 수 있어요.", "You can change it until voting closes."],
  retryConnection: ["서버 다시 연결", "Reconnect to the server"],
  stock: ["종목", "Stock"],
  perShare: ["1주 가격", "Price per share"],
  cash: ["현금", "CASH"],
  trade: ["주식 거래", "TRADE STOCK"],
  buy: ["매수", "BUY"],
  sell: ["매도", "SELL"],
  quantity: ["수량", "SHARES"],
  owned: ["보유", "OWNED"],
  orderTotal: ["예상 주문 금액", "Estimated order total"],
  notEnoughCash: ["주문 금액보다 보유 현금이 적습니다.", "The order costs more than your available cash."],
  notEnoughShares: ["매도하려는 수량보다 보유 주식이 적습니다.", "You do not own enough shares to sell that quantity."],
  availableToBuy: ["매수 가능", "Can buy"],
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

const savedNickname = localStorage.getItem("mad-world-nickname");
const state = {
  screen: "home", lang: localStorage.getItem("mad-world-lang") === "en" ? "en" : "ko",
  nickname: savedNickname === "Player_01" ? "" : savedNickname ?? "", roomId: "genesis", role: null, roleTarget: null, happiness: 50, cash: 1000000,
  holdings: {}, tradeQuantity: "1", tradePending: false, selectedStock: "HUMN", selectedVote: null, votedRound: null, voteSavedAt: 0, pendingVote: null, ballotKey: "",
  lobbyId: null, worldStatus: null, worldStatusPending: false, joining: false, connecting: false, backendReady: false, backendMessage: "",
  userId: null, playerRoster: [], lobbyChannel: null,
  gameState: null, gameSyncError: null, market: {}, liveTimer: null, syncTimer: null, serverOffsetMs: 0,
  toast: "", toastTimer: null,
};
let supabase = null;
let mountedViewKey = "";
let mountedRoster = null;
const browserTabId = crypto.randomUUID();
let presenceInFlight = false;
let presenceQueued = false;
let pageLeaving = false;
let reportedPresence = null;

const t = (key) => copy[key]?.[state.lang === "ko" ? 0 : 1] ?? key;
const fmt = (value) => new Intl.NumberFormat(state.lang === "ko" ? "ko-KR" : "en-US").format(Math.round(value));
const safe = (value) => String(value).replace(/[&<>"']/g, (ch) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[ch]);
const currentRoom = () => rooms.find((room) => room.id === state.roomId) || rooms[0];
function cardImage(card, alt = "", className = "") {
  const path = "/public/cards/" + card;
  return `<img class="${className}" src="${path}.webp" data-card-fallback="${path}.png" alt="${safe(alt)}" />`;
}

function roleImage() {
  const isRevealed = roles.includes(state.role);
  const description = isRevealed ? roleLabel(state.role) : state.lang === "ko" ? "카드 뒷면" : "Card back";
  return cardImage(isRevealed ? state.role : "card-back", description);
}
const quote = (ticker) => Number(state.market?.[ticker] || stocks.find((stock) => stock.ticker === ticker)?.price || 0);
const serverNow = () => Date.now() + state.serverOffsetMs;
const timeLeft = (deadline) => deadline ? Math.max(0, Math.ceil((new Date(deadline).getTime() - serverNow()) / 1000)) : null;
const clockText = (seconds) => seconds == null ? "--:--" : `${String(Math.floor(seconds / 60)).padStart(2,"0")}:${String(seconds % 60).padStart(2,"0")}`;
const roleLabel = (id) => roleLabels[id]?.[state.lang === "ko" ? 0 : 1] || (state.lang === "ko" ? "일반 투자자" : "General Investor");
const assetValue = () => state.cash + Object.entries(state.holdings).reduce((sum, [ticker, shares]) => sum + quote(ticker) * shares, 0);
const ownedShares = (ticker) => Number(state.holdings[ticker] || 0);

function orderDetails() {
  const ticker = state.selectedStock;
  const price = quote(ticker);
  const quantity = Number(state.tradeQuantity);
  const valid = Number.isInteger(quantity) && quantity >= 1 && quantity <= 10000;
  const maximumBuy = price > 0 ? Math.min(10000, Math.floor(state.cash / price)) : 0;
  const maximumSell = ownedShares(ticker);
  const active = valid && price > 0 && state.gameState?.status === "running" && timeLeft(state.gameState.ends_at) > 0 && !state.tradePending;
  return {
    ticker, quantity, valid, maximumBuy, maximumSell,
    total: price * quantity,
    buy: active && quantity <= maximumBuy,
    sell: active && quantity <= maximumSell,
  };
}

function setText(element, value) {
  if (element && element.textContent !== value) element.textContent = value;
}

function updateTradeControls(root) {
  const input = root.querySelector("#trade-quantity");
  if (!input) return;
  const order = orderDetails();
  setText(root.querySelector("[data-order-total]"), order.valid ? `₵${fmt(order.total)}` : "—");
  setText(root.querySelector("[data-trade-hint]"), `${t("availableToBuy")} ${fmt(order.maximumBuy)}`);
  root.querySelectorAll("[data-quantity]").forEach(button => {
    const pressed = String(order.valid && order.quantity === Number(button.dataset.quantity));
    if (button.getAttribute("aria-pressed") !== pressed) button.setAttribute("aria-pressed", pressed);
  });
  const buy = root.querySelector('[data-side="buy"]');
  const sell = root.querySelector('[data-side="sell"]');
  if (buy.disabled === order.buy) buy.disabled = !order.buy;
  if (sell.disabled === order.sell) sell.disabled = !order.sell;
}

function currentMusicTrack() {
  const game = state.gameState;
  const remaining = state.screen === "game" && game?.status === "running" ? timeLeft(game.ends_at) : null;
  return remaining > 0 && remaining <= 30 ? musicTracks.finale : musicTracks.calm;
}

function musicStatus() {
  if (!music.paused) return t("musicOn");
  if (resumeMusicOnClick) return t("musicPlay");
  return t("musicOff");
}

function updateMusicButton() {
  const button = document.querySelector('[data-action="music"]');
  if (!button) return;
  button.setAttribute("aria-pressed", String(!music.paused));
  setText(button.querySelector("[data-music-status]"), musicStatus());
}

function syncMusic(fromGesture = false) {
  if (!musicEnabled || (resumeMusicOnClick && !fromGesture)) return;
  const track = currentMusicTrack();
  if (!fromGesture && music.getAttribute("src") === track) return;

  resumeMusicOnClick = false;
  const request = ++musicRequest;
  if (music.getAttribute("src") !== track) music.src = track;

  void music.play().catch(error => {
    if (request !== musicRequest || !musicEnabled || error.name === "AbortError") return;
    resumeMusicOnClick = error.name === "NotAllowedError";
    updateMusicButton();
  });
}

function toggleMusic() {
  if (music.paused) {
    musicEnabled = true;
    localStorage.setItem(musicPreferenceKey, "on");
    syncMusic(true);
  } else {
    musicEnabled = false;
    resumeMusicOnClick = false;
    ++musicRequest;
    localStorage.setItem(musicPreferenceKey, "off");
    music.pause();
  }
  updateMusicButton();
}

function topbar() {
  const musicButton = `<button type="button" class="music-toggle" data-action="music" aria-label="${t("music")}"
    aria-pressed="${!music.paused}">${t("music")} <span data-music-status>${musicStatus()}</span></button>`;
  return `<header class="topbar"><a href="#" class="brand" data-action="home"><span class="brand-mark"><i></i><i></i></span><span>MAD <b>WORLD</b></span></a><div class="topbar-right"><span class="preview-badge"><i class="pulse-dot"></i>${state.backendReady?(state.lang==="ko"?"WORLD 01 접속 중":"WORLD 01 LIVE"):state.backendMessage?(state.lang==="ko"?"서버 연결 오류":"SERVER OFFLINE"):t("preview")}</span><nav class="main-nav"><button data-action="home">${t("home")}</button><button data-action="worlds">${t("world")}</button></nav>${musicButton}<div class="language-switch" role="group" aria-label="${t("language")}"><button class="language-button ${state.lang === "ko" ? "is-active" : ""}" data-action="language" data-lang="ko" aria-pressed="${state.lang === "ko"}">한국어</button><button class="language-button ${state.lang === "en" ? "is-active" : ""}" data-action="language" data-lang="en" aria-pressed="${state.lang === "en"}">EN</button></div></div></header>`;
}

function homeScreen() {
  return `<main class="screen home-screen"><section class="home-copy"><div class="eyebrow"><span class="eyebrow-line"></span>${t("heroEyebrow")}</div><div class="title-lockup"><h1>MAD<br /><em>WORLD</em></h1><span class="title-index">001<br />—<br />∞</span></div><p class="home-tagline">${t("tagline")}</p><p class="home-description">${t("heroDescription")}</p><label class="nickname-label">${t("nickname")}<input id="nickname" maxlength="20" value="${safe(state.nickname)}" placeholder="${t("nicknamePlaceholder")}" autocomplete="nickname" /></label><button class="primary-button" data-action="worlds"><span>${t("chooseWorld")}</span><b>↗</b></button><div class="home-foot"><span><i class="pulse-dot"></i> <span data-world-clock>${worldStatusText()}</span></span><span data-world-count>${participantBreakdown(rooms[0].humanCount ?? 0, rooms[0].botCount ?? 0)}</span></div></section><section class="home-visual"><div class="orbit orbit-a"></div><div class="orbit orbit-b"></div><div class="home-card-glow"></div><div class="hero-card-stack">${cardImage("card-back", "", "hero-card-back")}${cardImage("general_investor", roleLabel("general_investor"), "hero-card-front")}</div><div class="floating-chip chip-one">WORLD 01 <b>GENESIS</b></div><div class="floating-chip chip-two"><span>HAPPINESS INDEX</span><b>50 <i>↗</i></b></div><div class="visual-stamp">${t("demo")}<br />NO TRUST<br />NO MERCY</div></section></main>`;
}

function participantBreakdown(humanCount, botCount) {
  return `${t("humanPlayers")} ${fmt(humanCount)} · ${t("botPlayers")} ${fmt(botCount)}`;
}

function updateRoomOccupancy(status) {
  rooms[0].players = Number(status.player_count ?? 0);
  rooms[0].botCount = Number(status.bot_count ?? 0);
  rooms[0].humanCount = Number(status.human_count ?? (rooms[0].players - rooms[0].botCount));
}

function worldStatusText() {
  const status = state.worldStatus;
  if (!status) return t("worldChecking");
  if (status.status === "waiting") {
    const remaining = timeLeft(status.recruitment_deadline);
    if (remaining === 0) return t("worldStarting");
    return `${t("worldRecruiting")} ${clockText(remaining)}`;
  }
  if (status.status === "running") {
    return `${t("worldRunning")} ${clockText(timeLeft(status.ends_at))}`;
  }
  return t("worldEmpty");
}

async function refreshWorldStatus() {
  if (!state.backendReady || state.worldStatusPending) return;
  state.worldStatusPending = true;
  try {
    const { data, error } = await supabase.rpc("mad_world_get_server_status", { p_server_slug: "genesis" });
    if (error || !data) return;
    state.worldStatus = data;
    if (data.server_now) state.serverOffsetMs = new Date(data.server_now).getTime() - Date.now();
    updateRoomOccupancy(data);
    tickLiveClocks();
  } finally {
    state.worldStatusPending = false;
  }
}

function updateWorldEntry() {
  const button = document.querySelector('[data-action="join-room"]');
  if (!button) return;
  const running = state.worldStatus?.status === "running";
  const locked = running && !state.worldStatus.can_resume;
  button.disabled = locked || state.joining;
  const label = t(locked ? "matchLocked" : running ? "resumeMatch" : "joinMatch");
  setText(button.querySelector("[data-join-label]"), label);
  button.setAttribute("aria-label", `${rooms[0].name} · ${label}`);
}

function worldsScreen() {
  const room = rooms[0];
  return `<main class="screen sub-screen"><div class="section-heading"><div class="eyebrow"><span class="eyebrow-line"></span>${t("chooseWorld")}</div><h1>${t("selectWorldTitle")}</h1><p>${t("selectWorldSub")}</p></div><div class="world-grid"><article class="world-tile tone-lime selected"><button class="world-tile-button" data-action="join-room" data-room="${room.id}" aria-label="${room.name} ${t("join")}"><span class="tile-top"><span>WORLD 01</span><span class="tile-signal"><i class="pulse-dot"></i> <span data-world-clock>${worldStatusText()}</span></span></span><span class="tile-name">${room.name}</span><span class="tile-note">${room.note}</span><span class="tile-bottom"><span><small>${t("occupancy")}</small><b><span data-world-occupancy>${room.players}</span><i> / ${room.capacity ?? 50}</i></b><small data-world-count>${participantBreakdown(room.humanCount ?? 0, room.botCount ?? 0)}</small></span><span class="tile-join-label" data-join-label></span></span></button></article></div><button class="text-button" data-action="home">← ${t("back")}</button></main>`;
}
function seatLabel(number) {
  return number == null ? "" : String(number).padStart(2, "0");
}

function resultPlayerName(row) {
  const number = seatLabel(row.player_number);
  return number && row.nickname !== "Player_" + number
    ? "#" + number + " · " + row.nickname
    : row.nickname;
}

function lobbyScreen() {
  const room = currentRoom();
  return `<main class="screen sub-screen">
    <div class="lobby-header"><div>
      <div class="eyebrow"><span class="eyebrow-line"></span>${t("lobbyTitle")}</div>
      <h1>WORLD ${room.number}: <em>${room.name}</em></h1><p>${t("lobbySub")}</p>
    </div><div class="lobby-count">
      <strong><b data-lobby-total></b><span>/${room.capacity ?? 50}</span></strong>
      <small data-lobby-breakdown></small>
    </div></div>
    <div class="lobby-panel">
      <div class="panel-heading"><span>${t("playersJoined")}</span><span class="mono" data-lobby-status></span></div>
      <div class="player-grid" data-lobby-roster></div>
    </div>
    <div class="lobby-bottom">
      <div class="recruitment-clock"><span class="clock-ring" data-live-timer="recruitment"></span>
        <span><small data-lobby-clock-label></small><b data-lobby-note></b></span>
      </div>
      <button class="primary-button" data-action="role-screen"><span>${t("assignRole")}</span><b>↗</b></button>
    </div>
    <button class="text-button" data-action="worlds">← ${t("back")}</button>
  </main>`;
}

function updateLobbyView(root) {
  const game = state.gameState;
  const roster = state.playerRoster;
  const botCount = game?.bot_count ?? roster.filter(player => player.user_id === null).length;
  const humanCount = game?.human_count ?? roster.length - botCount;
  const started = game?.status === "running";
  setText(root.querySelector("[data-lobby-total]"), fmt(game?.player_count ?? roster.length));
  setText(root.querySelector("[data-lobby-breakdown]"), participantBreakdown(humanCount, botCount));
  setText(root.querySelector("[data-lobby-clock-label]"), started ? t("gameLabel") : t("waitingTimer"));
  setText(root.querySelector("[data-lobby-note]"), started ? t("matchInProgress") : t("botRecruitment"));

  if (mountedRoster === roster) return;
  mountedRoster = roster;
  root.querySelector("[data-lobby-roster]").innerHTML = roster.map((player, index) => {
    const isBot = player.user_id === null;
    const isYou = !isBot && player.user_id === state.userId;
    const avatar = player.player_number == null ? safe(player.nickname.slice(0, 3)) : "#" + seatLabel(player.player_number);
    return `<div class="player-pill ${isBot ? "bot" : isYou ? "you" : ""}">
      <span class="avatar avatar-${index % 5}">${avatar}</span>
      <span>${safe(player.nickname)}</span>${isYou ? `<i>${t("currentPlayer")}</i>` : ""}
    </div>`;
  }).join("") || (state.lang === "ko" ? "<p>참가자를 불러오는 중…</p>" : "<p>Loading players…</p>");
}
function roleScreen() {
  const title = state.role ? t("cardReveal") : state.lang === "ko"
    ? "당신의 목적은<br /><em>아직 비밀입니다.</em>" : "Your objective<br /><em>is still secret.</em>";
  return `<main class="screen role-screen">
    <div class="role-copy">
      <div class="eyebrow"><span class="eyebrow-line"></span>${t("roleTitle")}</div>
      <h1>${title}</h1>
      <p>${t("roleSub")}</p>
      <div class="role-lock-note">
        <span class="lock-icon">⌑</span>
        <span>${state.lang === "ko" ? "직업과 승리 조건은 본인에게만 표시됩니다." : "Your role and victory condition are private."}</span>
      </div>
      ${state.roleTarget ? `<p class="role-target">${t("secretTarget")} · ${safe(stockName(state.roleTarget))}</p>` : ""}
      <div class="role-countdown">
        <span id="role-timer-status" role="status"></span>
        <strong role="timer" aria-labelledby="role-timer-status" data-live-timer="role"></strong>
      </div>
      <button class="primary-button" data-action="${state.role ? "enter-game" : "draw-role"}"
        ${state.role ? 'aria-describedby="role-timer-status" disabled' : ""}>
        <span data-role-button-text>${state.role ? t("waitingForMatch") : t("drawRole")}</span><b>↗</b>
      </button>
      <button class="text-button" data-action="lobby">← ${t("back")}</button>
    </div>
    <div class="role-card-stage">
      <div class="card-aura"></div>
      <div class="role-card ${state.role ? "revealed" : ""}">${roleImage()}</div>
      <div class="card-caption">${state.role ? t("cardReveal") : (state.lang === "ko" ? "카드 뒷면" : "CARD FACE DOWN")}</div>
    </div>
  </main>`;
}

function canEnterMatch(game) {
  return game?.status === "running" && timeLeft(game.ends_at) > 0;
}

function updateRoleClock(game) {
  const running = game?.status === "running";
  const remaining = timeLeft(running ? game.ends_at : game?.recruitment_deadline);
  let label = t("worldChecking");
  if (game?.status === "waiting") label = t(remaining === 0 ? "checkingMatchStart" : "recruitmentStartsIn");
  if (running) label = t(remaining === 0 ? "checkingMatchResult" : "worldRunning");

  setText(document.getElementById("role-timer-status"), label);
  setText(document.querySelector('[data-live-timer="role"]'), clockText(remaining));
  const entry = document.querySelector('.role-screen [data-action="enter-game"]');
  if (!entry) return;
  const available = canEnterMatch(game);
  if (entry.disabled === available) entry.disabled = !available;
  setText(entry.querySelector("[data-role-button-text]"),
    available ? t("enterGame") : running ? t("checkingMatchResult")
      : t(remaining === 0 ? "checkingMatchStart" : "waitingForMatch"));
}

function currentBallot() {
  const game = state.gameState;
  if (game?.status !== "running" || !game.started_at) return { phase: "waiting" };

  const schedule = game.vote_schedule ?? { investment_seconds: 10, round_seconds: 6, ballot_seconds: 5, rounds: 46 };
  const now = serverNow();
  const firstBallot = Date.parse(game.started_at) + schedule.investment_seconds * 1000;
  const roundDuration = schedule.round_seconds * 1000;
  const index = Math.floor((now - firstBallot) / roundDuration);
  if (index < 0) return { phase: "investment", deadline: firstBallot };
  if (index >= Math.min(schedule.rounds, bills.length)) return { phase: "final", deadline: Date.parse(game.ends_at) };

  const deadline = firstBallot + index * roundDuration + schedule.ballot_seconds * 1000;
  return { phase: now < deadline ? "open" : "counting", round: index + 1, deadline };
}

const ballotKey = (ballot) => `${ballot.phase}:${ballot.round ?? 0}`;

function ballotPanel() {
  return `<div class="bill-panel panel">
    <div class="bill-top">
      <div class="panel-title"><span class="scale-icon">⚖</span>${t("activeBill")} <small data-ballot-number></small></div>
      <div class="vote-clock"><span data-ballot-clock-label></span><b data-live-timer="vote"></b></div>
    </div>
    <div class="bill-content">
      <div class="bill-category" data-ballot-category></div>
      <h2 data-ballot-title></h2><p data-ballot-detail hidden></p>
    </div>
    <div class="market-outlook" data-market-outlook hidden>
      <span data-outlook-title></span><strong data-outlook-stock></strong><div data-outlook-directions></div>
      <div data-happiness-outlook hidden></div>
    </div>
    <div class="predicted-row ballot-result">
      <span>${state.lang === "ko" ? "직전 투표 결과" : "Previous vote"}</span><b data-ballot-result></b>
    </div>
    <div class="live-tally" data-live-tally hidden>
      <span>${t("liveTally")}</span><b data-live-lead></b>
    </div>
    <div class="vote-options" hidden>${["pass", "compromise", "reject"].map((vote, index) => `
      <button class="vote-option ${vote}" data-action="vote" data-vote="${vote}" aria-pressed="false" disabled>
        <span>${["✓", "↔", "×"][index]}</span>${t(vote)}<small data-vote-count hidden></small>
      </button>`).join("")}</div>
    <div class="bill-footer" hidden><span data-ballot-feedback></span></div>
  </div>`;
}

const ballotChoices = ["pass", "compromise", "reject"];
const stockName = ticker => {
  const stock = stocks.find(item => item.ticker === ticker);
  return stock ? (state.lang === "ko" ? stock.nameKo : stock.nameEn) : ticker;
};

function voteGap(count) {
  return state.lang === "ko" ? `${fmt(count)}${t("voteMargin")}` : `${fmt(count)} ${t("voteMargin")}`;
}

function settledBallot(result) {
  if (!result) return "—";
  const title = `#${result.round} · ${t(result.choice)}`;
  if (!result.tally) return title;
  const totals = ballotChoices.map(choice => `${t(choice)} ${fmt(result.tally[choice] ?? 0)}`).join(" · ");
  const margin = result.margin === 0 ? t("settledTie") : voteGap(result.margin);
  return `${title} · ${margin}  |  ${totals}`;
}

function updateOutlook(root, ballot) {
  const game = state.gameState;
  const round = ballot.phase === "investment" ? 1
    : ballot.phase === "counting" ? ballot.round + 1 : ballot.round;
  const outlook = game?.market_outlooks?.[round];
  const box = root.querySelector("[data-market-outlook]");
  box.hidden = !outlook;
  if (!outlook) return;
  const previewing = ballot.phase === "investment" || ballot.phase === "counting";
  setText(root.querySelector("[data-outlook-title]"), previewing
    ? `${t("nextBillOutlook")} #${round} · ${state.lang === "ko" ? bills[round-1].titleKo : bills[round-1].titleEn}`
    : t("marketOutlook"));
  setText(root.querySelector("[data-outlook-stock]"), `${outlook.ticker} · ${stockName(outlook.ticker)}`);
  const direction = value => value > 0 ? "↑" : value < 0 ? "↓" : "→";
  setText(root.querySelector("[data-outlook-directions]"), ballotChoices.map(choice =>
    `${t(choice)} ${direction(outlook[choice])}`).join(" · "));
  const happiness = root.querySelector("[data-happiness-outlook]");
  happiness.hidden = outlook.happiness_pass == null;
  if (!happiness.hidden) setText(happiness, `${t("happinessOutlook")} · ${ballotChoices.map(choice =>
    `${t(choice)} ${direction(outlook["happiness_" + choice])}`).join(" · ")}`);
}

function updateLiveTally(root, ballot) {
  const visible = ballot.phase === "open" && state.gameState?.tactics_enabled;
  const tally = visible && liveTally?.round === ballot.round && liveTally.lobbyId === state.lobbyId ? liveTally.counts : null;
  const panel = root.querySelector("[data-live-tally]");
  panel.hidden = !visible;
  const ordered = ballotChoices.map(choice => [choice, Number(tally?.[choice] ?? 0)])
    .sort((a,b) => b[1]-a[1]);
  const [[leader, first], [, second]] = ordered;
  setText(root.querySelector("[data-live-lead]"), first === 0 ? t("noVotesYet")
    : first === second ? t("voteTie") : `${t(leader)} ${t("voteLead")} · ${voteGap(first-second)}`);
  for (const button of root.querySelectorAll("[data-vote]")) {
    const count = button.querySelector("[data-vote-count]");
    count.hidden = !visible;
    setText(count, fmt(tally?.[button.dataset.vote] ?? 0));
  }
}

async function refreshLiveTally(ballot, force = false) {
  if (!supabase || !state.lobbyId || !state.gameState?.tactics_enabled || ballot.phase !== "open"
      || state.screen !== "game" || document.visibilityState !== "visible" || tallyRequest
      || (!force && Date.now() < nextTallyAt)) return;
  const request = { lobbyId: state.lobbyId, round: ballot.round };
  tallyRequest = request;
  const remaining = ballot.deadline - serverNow();
  nextTallyAt = Date.now() + (remaining <= 3000 ? 500 : 900);
  try {
    const { data, error } = await supabase.rpc("mad_world_get_live_tally", {
      p_lobby_id: request.lobbyId, p_round: request.round,
    });
    const latest = currentBallot();
    if (!error && data?.counts && state.lobbyId === request.lobbyId && state.screen === "game"
      && latest.phase === "open" && latest.round === request.round) {
      liveTally = { ...request, counts: data.counts };
      updateLiveTally(document, latest);
    }
  } finally {
    if (tallyRequest === request) tallyRequest = null;
  }
}

function updateBallotPanel(root, ballot) {
  state.ballotKey = ballotKey(ballot);
  const bill = bills[ballot.round - 1];
  const voting = ballot.phase === "open";
  const pending = state.pendingVote?.round === ballot.round && !!bill;
  const selected = state.votedRound === ballot.round ? state.selectedVote : null;
  const phaseTitle = { investment: t("initialInvestment"), final: t("finalSettlement"), waiting: t("waitingTimer") };
  const last = state.gameState?.last_result;

  setText(root.querySelector("[data-ballot-number]"), bill ? `#${seatLabel(ballot.round)}/${bills.length}` : "");
  setText(root.querySelector("[data-ballot-category]"), bill?.category ?? "");
  setText(root.querySelector("[data-ballot-title]"), bill ? (state.lang === "ko" ? bill.titleKo : bill.titleEn) : phaseTitle[ballot.phase]);
  setText(root.querySelector("[data-ballot-result]"), settledBallot(last));
  updateOutlook(root, ballot);
  updateLiveTally(root, ballot);
  const clockLabel = { investment: t("initialInvestment"), open: t("voteEnds"),
    counting: t("ballotSettling"), final: t("finalCountdown") };
  setText(root.querySelector("[data-ballot-clock-label]"), clockLabel[ballot.phase] ?? "");
  const detail = root.querySelector("[data-ballot-detail]");
  const detailKey = { investment: "openingBellHelp", final: "finalSettlementHelp" }[ballot.phase];
  detail.hidden = !detailKey;
  setText(detail, detailKey ? t(detailKey) : "");

  root.querySelector(".vote-options").hidden = !bill;
  root.querySelector(".bill-footer").hidden = !bill;
  for (const button of root.querySelectorAll("[data-vote]")) {
    button.dataset.round = ballot.round ?? "";
    const chosen = selected === button.dataset.vote;
    button.disabled = !voting || pending;
    button.classList.toggle("selected", chosen);
    button.setAttribute("aria-pressed", String(chosen));
  }
  setText(root.querySelector("[data-ballot-feedback]"),
    pending ? t("ballotSubmitting") : selected
      ? `${t("voteSelected")}: ${t(selected)}${voting ? " · " + t("changeVoteHint") : ""}`
      : voting ? t("voteHint") : t("ballotSettling"));
}

function tradePanel() {
  const ticker = state.selectedStock;
  return `<section class="trade-panel panel" aria-labelledby="trade-title">
    <div class="trade-heading">
      <h2 id="trade-title">${t("trade")}</h2>
      <span>${t("cash")} <strong data-trade-cash></strong></span>
    </div>
    <div class="portfolio-impact" data-portfolio-impact hidden></div>
    <div class="order-fields">
      <label for="trade-stock">${t("stock")}
        <select id="trade-stock">
          ${stocks.map(stock => `<option value="${stock.ticker}" ${stock.ticker === ticker ? "selected" : ""}>
            ${stock.ticker} · ${state.lang === "ko" ? stock.nameKo : stock.nameEn}
          </option>`).join("")}
        </select>
      </label>
      <label for="trade-quantity">${t("quantity")}
        <input id="trade-quantity" type="number" min="1" max="10000" step="1" inputmode="numeric" value="${safe(state.tradeQuantity)}" />
      </label>
    </div>
    <div class="quantity-presets" role="group" aria-label="${t("quickQuantity")}">
      ${[1, 5, 10].map(quantity => `<button type="button" data-action="trade-quantity"
        data-quantity="${quantity}" aria-pressed="false">${quantity}</button>`).join("")}
    </div>
    <dl class="order-prices">
      <div><dt>${t("perShare")}</dt><dd data-trade-price></dd>
        <span class="trade-price-change" data-trade-change hidden></span>
      </div>
      <div><dt>${t("orderTotal")}</dt><dd data-order-total></dd></div>
    </dl>
    <div class="order-holdings">
      <span data-trade-hint></span>
      <span data-trade-owned></span>
    </div>
    <div class="trade-buttons">
      <button data-action="trade" data-side="buy" disabled>${t("buy")}</button>
      <button data-action="trade" data-side="sell" disabled>${t("sell")}</button>
    </div>
  </section>`;
}

const personalAbilities = {
  alien: ["행복도 감소", "Lower happiness", "세계 행복도를 15 낮춰요.", "Lower world happiness by 15."],
  ai_robot: ["0점 보정", "Zero adjustment", "행복도를 0 방향으로 최대 15 움직여요.", "Move happiness toward 0 by up to 15."],
  happiness_evangelist: ["행복도 정밀 상승", "Raise happiness precisely", "행복도를 100까지 최대 15 올려요.", "Raise happiness toward 100 by up to 15."],
  berserker: ["행복도 폭발", "Happiness surge", "세계 행복도를 15 올려요.", "Raise world happiness by 15."],
  industrial_spy: ["악재 정보 확인", "Reveal adverse news", "목표 종목이 하락할 다음 법안과 선택지를 나만 확인해요.", "Privately see the next bill and choice that would lower your target stock."],
  balance_advocate: ["균형 조정", "Restore balance", "행복도를 50 방향으로 최대 15 움직여요.", "Move happiness toward 50 by up to 15."],
};

function abilityGoal() {
  const current = state.happiness;
  const ko = state.lang === "ko";
  if (state.role === "industrial_spy" && state.roleTarget) {
    const ticker = state.roleTarget;
    const starting = stocks.find(stock => stock.ticker === ticker)?.price;
    const now = quote(ticker);
    if (starting) return ko
      ? `${ticker} 목표 ₵${fmt(starting/5)} 이하 · 현재 ₵${fmt(now)}`
      : `${ticker} target ≤ ₵${fmt(starting/5)} · Current ₵${fmt(now)}`;
  }
  const target = { alien: "0 미만", ai_robot: "0", happiness_evangelist: "100",
    berserker: "101 이상", balance_advocate: "50", general_investor: "1–99" };
  if (!target[state.role]) return "";
  const localTarget = !ko && state.role === "alien" ? "< 0"
    : !ko && state.role === "berserker" ? "≥ 101" : target[state.role];
  const rankHint = state.role === "general_investor"
    ? ko ? " · 일반 투자자 중 자산 1위" : " · Lead General Investors in assets" : "";
  return ko ? `행복도 목표 ${localTarget} · 현재 ${fmt(current)}${rankHint}`
    : `Happiness goal ${localTarget} · Current ${fmt(current)}${rankHint}`;
}

function abilityPanel() {
  return `<section class="ability-panel panel" aria-labelledby="ability-title">
    <div class="panel-title" id="ability-title">${t("abilityTitle")}</div>
    <strong data-ability-name></strong>
    <p data-ability-goal></p>
    <p data-ability-detail></p>
    <button class="ability-button" data-action="use-ability" disabled hidden></button>
    <p data-ability-effect hidden role="status"></p>
  </section>`;
}

function updateAbility(root) {
  const panel = root.querySelector(".ability-panel");
  if (!panel) return;
  const power = personalAbilities[state.role];
  const offset = state.lang === "ko" ? 0 : 1;
  const ability = state.gameState?.ability;
  const button = panel.querySelector('[data-action="use-ability"]');
  button.hidden = !power;
  button.disabled = !power || !ability?.enabled || ability?.used || !!abilityRequest || !canEnterMatch(state.gameState);
  setText(button, ability?.used ? t("abilityUsed") : t("abilityUse"));
  setText(panel.querySelector("[data-ability-name]"), power ? power[offset] : state.role ? roleLabel(state.role) : "");
  setText(panel.querySelector("[data-ability-goal]"), abilityGoal());
  setText(panel.querySelector("[data-ability-detail]"), power ? `${power[offset+2]} ${t(ability?.enabled ? "abilityOnce" : "abilityNext")}`
    : t(state.role ? "abilityNone" : "abilityDraw"));
  const result = panel.querySelector("[data-ability-effect]");
  const effect = ability?.effect;
  result.hidden = !effect;
  if (effect?.kind === "happiness") {
    setText(result, `${t("happiness")} ${effect.delta > 0 ? "+" : ""}${fmt(effect.delta)}`);
  } else if (effect?.kind === "intel") {
    const bill = bills[effect.round-1];
    const title = state.lang === "ko" ? bill?.titleKo : bill?.titleEn;
    setText(result, `${t("privateIntel")} · #${effect.round} ${title ?? ""} · ${effect.ticker} ${t(effect.choice)} ${effect.change_percent}%`);
  }
}

async function useAbility() {
  if (!state.lobbyId || !state.gameState?.ability?.enabled || state.gameState.ability.used
      || !canEnterMatch(state.gameState) || abilityRequest) return;
  const request = { lobbyId: state.lobbyId };
  abilityRequest = request;
  updateAbility(document);

  try {
    const { data, error } = await supabase.rpc("mad_world_use_ability", { p_lobby_id: request.lobbyId });
    if (request.lobbyId !== state.lobbyId) return;
    if (error) {
      const localized = {
        "Ability has no effect right now": t("abilityNoEffect"),
        "No upcoming adverse vote to reveal": t("abilityNoIntel"),
        "Ability already used": t("abilityUsed"),
      };
      flash(localized[error.message] ?? error.message);
    } else if (data) state.gameState.ability = data;
    await syncGameState(false);
  } finally {
    if (abilityRequest === request) abilityRequest = null;
    if (state.lobbyId === request.lobbyId) render();
  }
}

function chatPanel() {
  return `<section class="chat-panel panel">
    <button type="button" data-action="toggle-chat" class="chat-toggle" aria-expanded="false" aria-controls="match-chat-body">
      <span>${t("chatTitle")}</span><b data-chat-unread hidden></b><span aria-hidden="true" data-chat-chevron>▾</span>
    </button>
    <div id="match-chat-body" hidden>
      <div class="chat-log" data-chat-log role="log" aria-label="${t("chatTitle")}" tabindex="0"></div>
      <form class="chat-form" data-chat-form>
        <input name="message" aria-label="${t("chatPlaceholder")}" maxlength="180"
          placeholder="${t("chatPlaceholder")}" autocomplete="off" value="${safe(chat.draft)}" required />
        <button type="submit">${t("chatSend")}</button>
      </form>
    </div>
  </section>`;
}

function resetChat(lobbyId) {
  Object.assign(chat, { lobbyId, open: false, messages: [], seen: 0, rendered: null,
    nextFetch: 0, fetching: false, sending: false, draft: "" });
}

function chatBotText(bot) {
  const arrow = bot.direction > 0 ? "↑" : bot.direction < 0 ? "↓" : "→";
  const choice = t(bot.choice);
  if (state.lang === "ko") {
    if (bot.angle === "cool") return `지금 행복도를 더 올리는 건 위험하다고 봐. 나는 ${choice}.`;
    if (bot.angle === "raise") return `행복도가 이대로면 아쉬워. 이번엔 ${choice} 쪽이야.`;
    if (bot.angle === "steady") return `행복도를 크게 흔들 이유가 있나? 나는 ${choice}.`;
    return bot.round % 2 ? `#${bot.round}는 ${choice} 쪽이야. ${bot.ticker} ${arrow} 쪽으로 보고 있어.`
      : `이번엔 ${choice}에 한 표. ${bot.ticker} 반응은 ${arrow}로 예상해.`;
  }
  if (bot.angle === "cool") return `I wouldn't push happiness any higher right now. I'm picking ${choice}.`;
  if (bot.angle === "raise") return `I'd aim for higher happiness here. I'm leaning ${choice}.`;
  if (bot.angle === "steady") return `Why move happiness so far from here? I'm voting ${choice}.`;
  return bot.round % 2 ? `On #${bot.round}, I'm leaning ${choice}. I expect ${bot.ticker} ${arrow}.`
    : `My pick is ${choice} this round. I'm watching ${bot.ticker} ${arrow}.`;
}

function updateChat(root) {
  const toggle = root.querySelector('[data-action="toggle-chat"]');
  if (!toggle) return;
  const body = root.querySelector("#match-chat-body");
  const badge = root.querySelector("[data-chat-unread]");
  const log = root.querySelector("[data-chat-log]");
  toggle.setAttribute("aria-expanded", String(chat.open));
  setText(toggle.querySelector("[data-chat-chevron]"), chat.open ? "▴" : "▾");
  body.hidden = !chat.open;
  if (chat.open && chat.messages.length) chat.seen = chat.messages.at(-1).id;
  const unread = chat.messages.filter(message => message.id > chat.seen && !message.mine).length;
  badge.hidden = unread === 0;
  setText(badge, fmt(unread));
  root.querySelector("[data-chat-form] button").disabled = chat.sending;

  if (!chat.open || chat.rendered?.log === log && chat.rendered?.messages === chat.messages) return;
  const nearBottom = chat.rendered?.log !== log || log.scrollHeight-log.scrollTop-log.clientHeight < 32;
  if (!chat.messages.length) {
    log.replaceChildren(document.createTextNode(t("chatEmpty")));
  } else {
    const lastId = chat.rendered?.log === log && chat.rendered.messages.length
      ? chat.rendered.messages.at(-1).id : 0;
    if (!lastId) log.replaceChildren();
    const firstId = chat.messages[0].id;
    for (const child of [...log.children]) if (Number(child.dataset.messageId) < firstId) child.remove();
    for (const message of chat.messages.filter(message => message.id > lastId)) {
      const row = document.createElement("p");
      row.dataset.messageId = message.id;
      if (message.bot) row.className = "chat-bot";
      const name = document.createElement("b");
      name.textContent = message.nickname + (message.mine ? ` · ${t("currentPlayer")}` : "");
      const text = document.createElement("span");
      text.textContent = message.bot ? chatBotText(message.bot) : message.body;
      row.append(name, text);
      log.append(row);
    }
  }
  chat.rendered = { log, messages: chat.messages };
  if (nearBottom) log.scrollTop = log.scrollHeight;
}

async function refreshChat(force = false) {
  if (!supabase || !state.lobbyId || state.screen !== "game" || document.visibilityState !== "visible") return;
  if (chat.lobbyId !== state.lobbyId) resetChat(state.lobbyId);
  if (chat.fetching || (!force && Date.now() < chat.nextFetch)) return;
  const lobbyId = state.lobbyId;
  chat.fetching = true;
  chat.nextFetch = Date.now() + (chat.open ? 1000 : 2500);
  try {
    const { data, error } = await supabase.rpc("mad_world_get_chat", { p_lobby_id: lobbyId });
    if (!error && chat.lobbyId === lobbyId && Array.isArray(data)
        && chat.messages.at(-1)?.id !== data.at(-1)?.id) {
      chat.messages = data;
      updateChat(document);
    }
  } finally {
    if (chat.lobbyId === lobbyId) chat.fetching = false;
  }
}

async function sendChat(event) {
  event.preventDefault();
  const form = event.currentTarget;
  const input = form.elements.message;
  const message = input.value.trim();
  if (!message || chat.sending || !state.lobbyId) return;
  const lobbyId = state.lobbyId;
  chat.sending = true;
  updateChat(document);
  try {
    const { error } = await supabase.rpc("mad_world_send_chat", { p_lobby_id: lobbyId, p_text: message });
    if (lobbyId !== state.lobbyId) return;
    if (error) flash(error.message === "Wait a moment before sending another message" ? t("chatWait") : error.message);
    else {
      if (chat.draft.trim() === message) chat.draft = "";
      if (input.value.trim() === message) input.value = "";
      await refreshChat(true);
    }
  } finally {
    if (chat.lobbyId === lobbyId) {
      chat.sending = false;
      updateChat(document);
    }
  }
}

function happinessPanel() {
  return `<section class="happiness-panel panel">
    <div class="panel-title">${t("happiness")}</div>
    <div class="happiness-gauge" role="meter" aria-label="${t("happiness")}" aria-valuemin="-150" aria-valuemax="150" aria-valuenow="${state.happiness}">
      <div class="gauge-arc"></div>
      <div class="gauge-center"><strong data-world-happiness></strong><small> / 150</small></div>
    </div>
    <div class="mood-block"><span class="mood-label"><i class="pulse-dot"></i>${t("happinessMood")}</span>
      <p>${state.lang === "ko" ? "행복도는 법안 투표 결과에 따라 변합니다." : "Happiness changes when each bill is settled."}</p>
    </div>
  </section>`;
}

function marketPanel() {
  return `<section class="market-panel panel">
    <div class="market-heading"><div class="panel-title">${t("market")} <i class="live-chip">LIVE</i></div></div>
    <div class="stock-ticker">${stocks.map(stock => `
      <button data-action="select-stock" data-stock="${stock.ticker}" class="${state.selectedStock === stock.ticker ? "active" : ""}">
        ${stock.ticker} ₵${fmt(quote(stock.ticker))}
      </button>`).join("")}
    </div>
  </section>`;
}

function gameScreen() {
  const room = currentRoom();
  return `<main class="screen game-screen">
    <div class="game-topline">
      <span><i class="pulse-dot"></i> WORLD ${room.number}: ${room.name}</span>
      <span data-game-participants></span>
      <span class="mono" data-live-timer="game"></span>
    </div>
    <div class="game-layout">
      ${tradePanel()}
      <section class="ballot-column">
        <div class="breaking-news"><span>${t("news")}</span><b data-game-news></b></div>
        ${ballotPanel()}
        ${chatPanel()}
      </section>
      <div class="world-column">
        ${abilityPanel()}
        ${happinessPanel()}
      </div>
      ${marketPanel()}
      <aside class="portfolio-panel panel">
        <div><small>${t("portfolio")}</small><strong class="asset-value" data-game-assets></strong></div>
        <div><small>${t("role")}</small><b data-game-role></b></div>
      </aside>
    </div>
  </main>`;
}
function updateBreakingNews(root) {
  const game = state.gameState;
  const event = game?.ability_event;
  const last = game?.last_result;
  const news = event && serverNow()-Date.parse(event.at) < 6500
    ? `${t("abilityNews")} · ${t("happiness")} ${event.delta > 0 ? "+" : ""}${fmt(event.delta)}`
    : last
      ? `${state.lang === "ko" ? "법안" : "Bill"} #${last.round}: ${t(last.choice)} · ${t("happiness")} ${last.happiness_change > 0 ? "+" : ""}${last.happiness_change}`
      : state.lang === "ko" ? "첫 투표 결과를 기다리는 중" : "Waiting for the first bill to settle";
  setText(root.querySelector("[data-game-news]"), news);
}

function updateGameView(root) {
  const game = state.gameState;
  const last = game?.last_result;
  setText(root.querySelector("[data-game-participants]"), participantBreakdown(game?.human_count ?? 0, game?.bot_count ?? 0));
  setText(root.querySelector("[data-game-assets]"), `₵${fmt(assetValue())}`);
  setText(root.querySelector("[data-game-role]"), state.role
    ? [roleLabel(state.role), state.roleTarget ? `${t("secretTarget")}: ${state.roleTarget}` : ""].filter(Boolean).join(" · ")
    : "—");
  const impact = game?.portfolio_impact;
  const impactBox = root.querySelector("[data-portfolio-impact]");
  impactBox.hidden = !impact;
  if (impact) {
    const delta = Number(impact.delta);
    impactBox.dataset.direction = delta > 0 ? "up" : delta < 0 ? "down" : "flat";
    setText(impactBox, `#${impact.round} · ${t("portfolioImpact")} ${delta > 0 ? "+" : delta < 0 ? "−" : ""}₵${fmt(Math.abs(delta))}`);
  }
  updateBreakingNews(root);
  setText(root.querySelector("[data-world-happiness]"), fmt(state.happiness));
  const meter = root.querySelector(".happiness-gauge");
  const percentage = Math.max(0, Math.min(100, (state.happiness + 150) / 3));
  meter.setAttribute("aria-valuenow", state.happiness);
  meter.querySelector(".gauge-arc").style.setProperty("--gauge-fill", `${percentage * 0.75}%`);

  const ticker = state.selectedStock;
  const stockInput = root.querySelector("#trade-stock");
  if (stockInput.value !== ticker) stockInput.value = ticker;
  setText(root.querySelector("[data-trade-cash]"), `₵${fmt(state.cash)}`);
  const price = quote(ticker);
  setText(root.querySelector("[data-trade-price]"), `₵${fmt(price)}`);
  const change = root.querySelector("[data-trade-change]");
  const previousPrice = Number(last?.market_before?.[ticker] ?? 0);
  change.hidden = previousPrice <= 0;
  if (previousPrice > 0) {
    const percentage = price / previousPrice - 1;
    const direction = percentage > 0 ? "up" : percentage < 0 ? "down" : "flat";
    if (change.dataset.direction !== direction) change.dataset.direction = direction;
    const percent = new Intl.NumberFormat(state.lang === "ko" ? "ko-KR" : "en-US", {
      style: "percent", minimumFractionDigits: 1, maximumFractionDigits: 1, signDisplay: "exceptZero",
    }).format(percentage);
    setText(change, `${t("lastBillChange")} ${percent}`);
  }
  setText(root.querySelector("[data-trade-owned]"), `${t("owned")} ${fmt(ownedShares(ticker))}`);
  root.querySelectorAll("[data-stock]").forEach(button => {
    const stock = button.dataset.stock;
    button.classList.toggle("active", ticker === stock);
    setText(button, `${stock} ₵${fmt(quote(stock))}`);
  });
  updateTradeControls(root);
  updateBallotPanel(root, currentBallot());
  updateAbility(root);
  updateChat(root);
}

function resultsScreen() {
  const room = currentRoom();
  const game = state.gameState;
  const rows = game?.results ?? [];
  const own = rows.find(row => row.user_id === state.userId && !row.is_bot);
  const role = own?.role ?? state.role;
  const outcome = own?.mission_success;
  const missionText = outcome === true ? t("missionPassed") : outcome === false ? t("missionFailed") : "—";
  const missionStyle = outcome === true ? "success" : outcome === false ? "failure" : "";

  const standings = rows.map((row,index) => {
    const total = row.final_assets ?? (Number(row.cash) + Object.entries(row.holdings ?? {})
      .reduce((sum,[ticker,qty]) => sum+quote(ticker)*Number(qty),0));
    return `<div class="leader-row ${row.is_bot ? "bot" : row.user_id === state.userId ? "you" : ""}">
      <span class="rank-number">${seatLabel(row.asset_rank ?? index+1)}</span>
      <span>${safe(resultPlayerName(row))}</span>
      <span>${row.role ? roleLabel(row.role) : "—"}${row.is_bot && row.mission_success === true
        ? `<small class="mission-result success"> · ${t("missionPassed")}</small>` : ""}</span>
      <b>₵${fmt(total)}</b>
    </div>`;
  }).join("");

  return `<main class="screen results-screen">
    <div class="results-hero"><div class="eyebrow">${t("results")} · WORLD ${room.number}</div>
      <h1>${state.lang === "ko" ? "경기 종료" : "MATCH COMPLETE"}</h1>
      ${game?.last_result?.tally ? `<p>${safe(settledBallot(game.last_result))}</p>` : ""}
    </div>
    <div class="results-summary">
      <div class="summary-card"><small>${t("finalHappiness")}</small><strong>${game?.happiness ?? 0}</strong></div>
      <div class="summary-card"><small>${t("yourMission")}${role ? " · " + roleLabel(role) : ""}</small>
        <strong class="mission-result ${missionStyle}">${missionText}</strong>
      </div>
    </div>
    <section class="leaderboard panel">
      <div class="leaderboard-heading"><div><div class="eyebrow">${t("leaderboard")}</div>
        <h2>WORLD ${room.number}: ${room.name}</h2></div><span>${rows.length} ${t("players")}</span></div>
      <div class="leader-row table-head"><span>${t("rank")}</span><span>${t("player")}</span><span>${t("role")}</span><span>${t("finalAssets")}</span></div>
      ${standings}
    </section>
    <div class="result-actions">
      <button class="primary-button" data-action="replay"><span>${t("playNewMatch")}</span><b>↗</b></button>
      <button class="secondary-button" data-action="home">${t("returnHome")}</button>
    </div>
  </main>`;
}
function render() {
  const screens = { home: homeScreen, worlds: worldsScreen, lobby: lobbyScreen, role: roleScreen, game: gameScreen, results: resultsScreen };
  const app = document.getElementById("app");
  const roleView = state.screen === "role" || state.screen === "results" ? [state.role, state.roleTarget] : "";
  const viewKey = JSON.stringify([state.screen, state.lang, state.backendReady, !!state.backendMessage,
    state.screen === "lobby" || state.screen === "game" || state.screen === "results" ? state.lobbyId : "", roleView]);

  if (mountedViewKey !== viewKey) {
    mountedViewKey = viewKey;
    mountedRoster = null;
    mountView(app, screens);
  }
  if (state.screen === "lobby") updateLobbyView(app);
  if (state.screen === "game") updateGameView(app);
  const toast = app.querySelector("[data-toast]");
  setText(toast, state.toast);
  toast.hidden = !state.toast;
  tickLiveClocks();
  void syncPresence();
}

function mountView(app, screens) {
  const focused = document.activeElement;
  const restoreQuantityFocus = focused?.id === "trade-quantity";
  const restoreNicknameFocus = focused?.id === "nickname";
  const nicknameSelection = restoreNicknameFocus ? [focused.selectionStart, focused.selectionEnd] : null;
  app.innerHTML = `${topbar()}${(screens[state.screen] || homeScreen)()}<footer class="footer"><span>© MAD WORLD</span><span>${t("tagline")}</span><span>${state.backendReady ? "SUPABASE LIVE · WORLD 01" : "PREVIEW MODE"}</span></footer><div class="toast" role="status" data-toast hidden></div>`;
  app.querySelectorAll("[data-card-fallback]").forEach((image) => {
    const useOriginal = () => { image.src = image.dataset.cardFallback; };
    image.addEventListener("error", useOriginal, { once: true });
  });
  document.documentElement.lang = state.lang;
  const nicknameInput = app.querySelector("#nickname");
  if (nicknameInput) {
    nicknameInput.addEventListener("input", () => { state.nickname = nicknameInput.value; });
    if (nicknameSelection) {
      nicknameInput.focus({ preventScroll: true });
      nicknameInput.setSelectionRange(...nicknameSelection);
    }
  }
  const stockInput = app.querySelector("#trade-stock");
  if (stockInput) {
    stockInput.addEventListener("change", () => {
      state.selectedStock = stockInput.value;
      render();
    });
    if (focused?.id === "trade-stock") stockInput.focus({ preventScroll: true });
  }
  const quantityInput = app.querySelector("#trade-quantity");
  if (quantityInput) {
    quantityInput.addEventListener("input", () => {
      state.tradeQuantity = quantityInput.value;
      updateTradeControls(app);
    });
    if (restoreQuantityFocus) quantityInput.focus({ preventScroll: true });
  }
  bindActions(app);
  const chatForm = app.querySelector("[data-chat-form]");
  if (chatForm) {
    chatForm.addEventListener("submit", sendChat);
    chatForm.elements.message.addEventListener("input", event => { chat.draft = event.target.value; });
  }
}

async function initBackend() {
  if (state.connecting) return;
  state.connecting = true;
  try {
    const response=await fetch("/api/config",{cache:"no-store"});
    if(!response.ok) throw new Error("Game server configuration is unavailable");
    const config=await response.json();
    if(!config.supabaseUrl||!config.supabasePublishableKey) throw new Error("Game server is not configured");
    const { createClient } = await import(supabaseModule);
    supabase = createClient(config.supabaseUrl, config.supabasePublishableKey);
    const {data:{session}}=await supabase.auth.getSession();
    if(!session){const {data,error}=await supabase.auth.signInAnonymously();if(error)throw error;state.userId=data.user?.id||null;}
    else state.userId=session.user?.id||null;
    if (!state.userId) throw new Error("Game guest session unavailable");
    const {data:servers,error}=await supabase.from("mad_world_servers").select("slug,name,capacity").eq("slug","genesis");
    if(error)throw error;
    if(servers?.[0])rooms=[{...rooms[0],name:servers[0].name,capacity:servers[0].capacity}];
    state.backendReady = true;
    await refreshWorldStatus();
    const savedLobby=localStorage.getItem("mad-world-lobby");
    if (savedLobby) {
      state.lobbyId = savedLobby;
      const ok = await syncGameState(false);
      if (ok) {
        await restoreRole(savedLobby);
        if (state.gameState.status === "finished") {
          state.screen = "results";
        } else {
          state.screen = state.gameState.status === "running" && state.role ? "game" : "lobby";
          await refreshRoster();
          subscribeLobby();
        }
      } else if (state.lobbyId) {
        state.screen = "lobby";
        subscribeLobby();
      }
    }
    startLiveLoops();
    render();
  } catch(error) {
    state.backendReady=false;state.backendMessage=error?.message||"Game server unavailable";
    console.error("MAD WORLD backend unavailable:", state.backendMessage);
    render();
  } finally {
    state.connecting = false;
  }
}

async function restoreRole(lobbyId) {
  const { data, error } = await supabase.from("mad_world_private_roles")
    .select("role_id,target_ticker").eq("lobby_id", lobbyId).eq("user_id", state.userId).maybeSingle();
  if (!error && data?.role_id && state.lobbyId === lobbyId) {
    state.role = data.role_id;
    state.roleTarget = data.target_ticker ?? null;
  }
}

function visibleMatchView() {
  if (pageLeaving || document.visibilityState !== "visible" || !state.lobbyId
      || state.gameState?.status === "finished") return null;
  if (state.screen === "game") return "playing";
  if (state.screen === "lobby" || state.screen === "role") return "ready";
  return null;
}

async function syncPresence() {
  if (!supabase || !state.backendReady) return;
  const view = visibleMatchView();
  const lobbyId = view ? state.lobbyId : null;
  if (presenceInFlight) {
    presenceQueued = true;
    return;
  }
  if (!lobbyId && !reportedPresence) return;
  if (reportedPresence?.lobbyId === lobbyId && reportedPresence.view === view
      && Date.now() - reportedPresence.sentAt < 5000) return;

  presenceInFlight = true;
  try {
    if (reportedPresence && reportedPresence.lobbyId !== lobbyId) {
      const previous = reportedPresence;
      const { error } = await supabase.rpc("mad_world_set_presence", {
        p_lobby_id: previous.lobbyId, p_tab_id: browserTabId, p_view: "left",
      });
      if (error) return;
      reportedPresence = null;
    }
    if (lobbyId && lobbyId === state.lobbyId && visibleMatchView() === view) {
      const { data, error } = await supabase.rpc("mad_world_set_presence", {
        p_lobby_id: lobbyId, p_tab_id: browserTabId, p_view: view,
      });
      if (!error && data) reportedPresence = { lobbyId, view, sentAt: Date.now() };
    }
  } finally {
    presenceInFlight = false;
    if (presenceQueued) {
      presenceQueued = false;
      void syncPresence();
    }
  }
}

async function syncGameState(shouldRender=true) {
  if(!supabase||!state.backendReady||!state.lobbyId)return false;
  const lobbyId = state.lobbyId;
  const requestedAt = Date.now();
  const { data, error } = await supabase.rpc("mad_world_get_game_state", { p_lobby_id: lobbyId });
  if (lobbyId !== state.lobbyId) return false;
  state.gameSyncError = error;
  if (error?.message === "Match already in progress" || error?.message === "Join the world first" || data?.cancelled) {
    resetLobby();
    state.screen = "worlds";
    if (data?.cancelled) flash(t("matchCancelled"));
    else if (error?.message === "Match already in progress") flash(t("matchLocked"));
    else render();
    void refreshWorldStatus();
    return false;
  }
  if (error || !data) return false;
  const previous = state.gameState;
  if (previous && data.server_now < previous.server_now) return true;
  state.gameState = data;
  state.serverOffsetMs = Date.parse(data.server_now) - (requestedAt + Date.now()) / 2;
  state.happiness = Number(data.happiness ?? state.happiness);
  state.cash = Number(data.cash ?? state.cash);
  state.holdings = data.holdings ?? {};
  state.market = data.market ?? {};
  const serverRound = data.round_number + 1;
  if (data.my_vote && state.pendingVote?.round !== serverRound && requestedAt >= state.voteSavedAt
      && (state.votedRound === null || serverRound >= state.votedRound)) {
    state.votedRound = serverRound;
    state.selectedVote = data.my_vote;
  }
  const fields = [
    "status", "round_number", "voting_open", "vote_deadline", "happiness", "market",
    "player_count", "human_count", "bot_count", "my_vote", "cash", "holdings", "last_result", "portfolio_impact", "market_outlooks", "ability", "ability_event",
  ];
  const changed = !previous || fields.some(key => JSON.stringify(previous[key]) !== JSON.stringify(data[key]));
  if (data.status === "finished") {
    unsubscribeLobby();
    if (["game", "role", "lobby"].includes(state.screen)) state.screen = "results";
  }
  if(shouldRender&&changed)render();
  return true;
}

function tickLiveClocks() {
  syncMusic();
  const room = rooms[0];
  document.querySelectorAll("[data-world-clock]").forEach(el => setText(el, worldStatusText()));
  document.querySelectorAll("[data-world-occupancy]").forEach(el => setText(el, fmt(room.players)));
  document.querySelectorAll("[data-world-count]").forEach(el => {
    setText(el, participantBreakdown(room.humanCount ?? 0, room.botCount ?? 0));
  });
  if (state.screen === "worlds") updateWorldEntry();
  const game = state.gameState;
  if (state.screen === "lobby") {
    const running = game?.status === "running";
    const countdown = clockText(timeLeft(running ? game.ends_at : game?.recruitment_deadline));
    setText(document.querySelector('[data-live-timer="recruitment"]'), countdown);
    setText(document.querySelector("[data-lobby-status]"), running ? t("matchInProgress") : `${t("recruitmentStartsIn")} ${countdown}`);
  }
  if (state.screen === "role") updateRoleClock(game);
  if (state.screen === "game") {
    const ballot = currentBallot();
    if (state.ballotKey !== ballotKey(ballot)) updateBallotPanel(document, ballot);
    void refreshLiveTally(ballot);
    void refreshChat();
    updateBreakingNews(document);
    setText(document.querySelector('[data-live-timer="game"]'), clockText(timeLeft(game?.ends_at)));
    setText(document.querySelector('[data-live-timer="vote"]'),
      ballot.phase === "counting" ? "00:00" : clockText(timeLeft(ballot.deadline)));
    if (timeLeft(game?.ends_at) === 0) {
      updateTradeControls(document);
      updateAbility(document);
    }
  }
}
function startLiveLoops() {
  clearInterval(state.liveTimer);
  clearInterval(state.syncTimer);
  state.liveTimer = setInterval(tickLiveClocks, 250);
  state.syncTimer = setInterval(async () => {
    await syncPresence();
    if (state.lobbyId && state.gameState?.status !== "finished") {
      await syncGameState(true);
      if (state.screen === "lobby") await refreshRoster();
    }
    if (state.screen === "home" || state.screen === "worlds") await refreshWorldStatus();
  }, 2500);
}

function unsubscribeLobby() {
  if (!state.lobbyChannel) return;
  void supabase.removeChannel(state.lobbyChannel);
  state.lobbyChannel = null;
}

function subscribeLobby() {
  if (!supabase || !state.lobbyId || state.gameState?.status === "finished") return;
  unsubscribeLobby();
  state.lobbyChannel = supabase.channel(`mad-world-${state.lobbyId}`)
    .on("postgres_changes", { event: "*", schema: "public", table: "mad_world_lobbies", filter: `id=eq.${state.lobbyId}` },
      () => { void syncGameState(true); })
    .subscribe();
}

function dismissFinishedMatch() {
  if (state.gameState?.status === "finished") resetLobby();
}

function resetLobby() {
  unsubscribeLobby();
  state.lobbyId = null;
  state.gameState = null;
  state.playerRoster = [];
  state.role = null;
  state.roleTarget = null;
  liveTally = null;
  resetChat(null);
  localStorage.removeItem("mad-world-lobby");
}

async function joinRoom(serverSlug) {
  if (!state.backendReady) {
    await initBackend();
    if (!state.backendReady) { flash(t("retryConnection")); return; }
    if (state.screen !== "worlds") return;
  }
  if (state.joining) return;
  state.joining = true;
  updateWorldEntry();
  const nicknameInput = document.getElementById("nickname");
  if (nicknameInput) state.nickname = nicknameInput.value.trim();
  const { data, error } = await supabase.rpc("mad_world_join_session", {
    p_server_slug: serverSlug, p_nickname: state.nickname, p_tab_id: browserTabId,
  });
  state.joining = false;
  updateWorldEntry();
  if (error) {
    if (error.message === "Match already in progress") {
      flash(t("matchLocked"));
      void refreshWorldStatus();
    } else flash(error.message);
    return;
  }
  const joined = Array.isArray(data) ? data[0] : data;
  if (!joined?.lobby_id) { flash(state.lang === "ko" ? "경기 정보를 불러오지 못했습니다." : "Could not load the match."); return; }
  unsubscribeLobby();
  if (state.lobbyId !== joined.lobby_id) {
    state.role = null;
    state.roleTarget = null;
    liveTally = null;
    resetChat(joined.lobby_id);
    state.happiness = 50;
    state.cash = 1000000;
    state.holdings = {};
    state.market = {};
    state.tradeQuantity = "1";
    state.selectedVote = null;
    state.votedRound = null;
    state.voteSavedAt = 0;
    state.pendingVote = null;
    state.gameState = null;
    state.playerRoster = [];
  }
  state.lobbyId = joined.lobby_id;
  localStorage.setItem("mad-world-lobby", state.lobbyId);
  localStorage.setItem("mad-world-nickname", state.nickname);
  state.screen = "lobby";
  render();
  await syncGameState(false);
  if (state.lobbyId !== joined.lobby_id) return;
  await restoreRole(joined.lobby_id);
  if (state.screen === "lobby" && state.role && canEnterMatch(state.gameState)) state.screen = "game";
  else await refreshRoster();
  subscribeLobby();
  render();
}

async function refreshRoster(){
  if(!supabase||!state.lobbyId)return;
  const lobbyId = state.lobbyId;
  const {data,error}=await supabase.rpc("mad_world_get_roster",{p_lobby_id:lobbyId});
  if (state.lobbyId === lobbyId && !error && JSON.stringify(data ?? []) !== JSON.stringify(state.playerRoster)) {
    state.playerRoster = data ?? [];
    if (state.screen === "lobby") render();
  }
}

async function drawRole() {
  if(!supabase||!state.backendReady||!state.lobbyId){flash(state.lang==="ko"?"먼저 서버에 입장해 주세요.":"Join the world first.");return;}
  const lobbyId = state.lobbyId;
  const { data, error } = await supabase.rpc("mad_world_draw_role", { p_lobby_id: lobbyId });
  if (state.lobbyId !== lobbyId) return;
  if (error) { flash(error.message); return; }
  state.role = data;
  await restoreRole(lobbyId);
  if (state.lobbyId === lobbyId) render();
}

async function submitVote(choice, round) {
  const ballot = currentBallot();
  if (ballot.phase !== "open" || round !== ballot.round || state.pendingVote?.round === round) return;
  if (state.votedRound === round && state.selectedVote === choice) return;

  const pending = { lobbyId: state.lobbyId, round };
  state.pendingVote = pending;
  render();
  const { error } = await supabase.rpc("mad_world_submit_vote", {
    p_lobby_id: pending.lobbyId,
    p_round: round,
    p_choice: choice,
  });
  if (state.pendingVote === pending) state.pendingVote = null;
  if (state.lobbyId !== pending.lobbyId) return;
  if (error) {
    const messages = {
      "Voting is closed for this bill": t("ballotClosed"),
    };
    flash(messages[error.message] ?? error.message);
  } else {
    if (state.votedRound === null || round >= state.votedRound) {
      state.votedRound = round;
      state.selectedVote = choice;
      state.voteSavedAt = Date.now();
    }
    render();
  }
  void refreshLiveTally(currentBallot(), true);
  await syncGameState();
}

async function trade(side) {
  const order = orderDetails();
  if (!order[side]) return;
  state.tradePending = true;
  updateTradeControls(document);
  try {
    const { data, error } = await supabase.rpc("mad_world_trade", {
      p_lobby_id: state.lobbyId,
      p_ticker: order.ticker,
      p_quantity: order.quantity,
      p_side: side,
    });
    if (error) {
      await syncGameState(false);
      const message = {
        "Not enough cash": t("notEnoughCash"),
        "Not enough shares": t("notEnoughShares"),
        "Trading is only available during a live match": state.lang === "ko" ? "경기 중에만 거래할 수 있어요." : error.message,
      }[error.message] ?? error.message;
      flash(message);
      return;
    }
    state.cash = Number(data.cash);
    state.holdings = data.holdings;
    state.market = data.market;
    await syncGameState(false);
  } finally {
    state.tradePending = false;
    render();
  }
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
    if (action === "music") { toggleMusic(); return; }
    if (resumeMusicOnClick && event.isTrusted) syncMusic(true);
    if (action === "language") { state.lang = el.dataset.lang; localStorage.setItem("mad-world-lang", state.lang); render(); return; }
    if (action === "home") {
      event.preventDefault();
      dismissFinishedMatch();
      state.screen = "home";
      render();
      void refreshWorldStatus();
      return;
    }
    if (action === "worlds" || action === "replay") {
      const input = document.getElementById("nickname");
      if (input) state.nickname = input.value.trim();
      dismissFinishedMatch();
      state.screen = "worlds";
      render();
      void refreshWorldStatus();
      return;
    }
    if (action === "join-room") { void joinRoom(el.dataset.room); return; }
    if (action === "lobby") { state.screen = "lobby"; render(); return; }
    if (action === "role-screen") { state.screen = "role"; render(); return; }
    if (action === "draw-role") { void drawRole(); return; }
    if (action === "enter-game") {
      if (!canEnterMatch(state.gameState)) {
        updateRoleClock(state.gameState);
        return;
      }
      state.screen = "game";
      render();
      return;
    }
    if (action === "vote") { void submitVote(el.dataset.vote, Number(el.dataset.round)); return; }
    if (action === "use-ability") { void useAbility(); return; }
    if (action === "toggle-chat") {
      const open = !chat.open;
      if (chat.lobbyId !== state.lobbyId) resetChat(state.lobbyId);
      chat.open = open;
      updateChat(document);
      if (open) void refreshChat(true);
      return;
    }
    if (action === "trade-quantity") {
      state.tradeQuantity = el.dataset.quantity;
      root.querySelector("#trade-quantity").value = state.tradeQuantity;
      updateTradeControls(root);
      return;
    }
    if (action === "trade") { void trade(el.dataset.side); return; }
    if (action === "select-stock") { state.selectedStock = el.dataset.stock; render(); return; }
    if (action === "results") { if(state.gameState?.status==="finished"){state.screen="results";render();} return; }
  }));
}

music.addEventListener("play", updateMusicButton);
music.addEventListener("pause", updateMusicButton);
music.addEventListener("error", updateMusicButton);

document.addEventListener("visibilitychange", () => { void syncPresence(); });
window.addEventListener("pagehide", () => { pageLeaving = true; void syncPresence(); });
window.addEventListener("pageshow", () => { pageLeaving = false; void syncPresence(); });
render();
void initBackend();
