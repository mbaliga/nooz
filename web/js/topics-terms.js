// topics-terms.js -- the topics and the English words and feed categories that
// lead to them. Data only, so that it can be read by an engine that cannot run
// topics.js's matchers: the native Ubuntu Touch and Linux app shares this list
// (native/src/topics.mjs) and Qt's JavaScript has no \p{L} in regular expressions.

export const TOPICS = [
  { key: 'politics', label: 'Politics' },
  { key: 'conflict', label: 'Conflict' },
  { key: 'business', label: 'Business' },
  { key: 'tech', label: 'Technology' },
  { key: 'science', label: 'Science' },
  { key: 'climate', label: 'Climate' },
  { key: 'health', label: 'Health' },
  { key: 'culture', label: 'Culture' },
  { key: 'sport', label: 'Sport' },
  { key: 'general', label: 'General' },
];

export const TERMS = {
  politics: ['election', 'parliament', 'congress', 'senate', 'president', 'prime minister',
    'government', 'policy', 'minister', 'lawmaker', 'legislation', 'vote', 'voter',
    'campaign', 'democrat', 'republican', 'coalition', 'referendum', 'cabinet',
    'diplomacy', 'sanction', 'supreme court', 'governor', 'impeachment', 'ballot'],
  conflict: ['war', 'airstrike', 'missile', 'troops', 'ceasefire', 'militant', 'insurgent',
    'gunfire', 'shelling', 'offensive', 'casualties', 'hostage', 'terror', 'militia',
    'occupation', 'invasion', 'border clash', 'rebel', 'drone strike', 'genocide',
    'armed forces', 'front line'],
  business: ['market', 'stocks', 'shares', 'economy', 'inflation', 'interest rate', 'gdp',
    'revenue', 'profit', 'earnings', 'merger', 'acquisition', 'ipo', 'startup',
    'trade', 'tariff', 'central bank', 'recession', 'unemployment', 'currency',
    'investor', 'nasdaq', 'quarterly'],
  tech: ['software', 'app', 'smartphone', 'chip', 'semiconductor', 'artificial intelligence',
    'machine learning', 'algorithm', 'cybersecurity', 'data breach', 'cloud',
    'gadget', 'processor', 'open source', 'encryption', 'social media', 'silicon',
    'robot', 'quantum computing'],
  science: ['research', 'study', 'scientist', 'physics', 'astronomy', 'space', 'nasa',
    'galaxy', 'particle', 'genome', 'biology', 'chemistry', 'experiment', 'telescope',
    'satellite', 'spacecraft', 'fossil', 'evolution', 'laboratory'],
  climate: ['climate', 'climate change', 'global warming', 'emissions', 'carbon', 'renewable',
    'solar', 'wind power', 'drought', 'flood', 'wildfire', 'heatwave', 'biodiversity',
    'deforestation', 'greenhouse', 'monsoon', 'pollution', 'net zero', 'glacier', 'cyclone'],
  health: ['health', 'hospital', 'disease', 'virus', 'vaccine', 'outbreak', 'pandemic',
    'cancer', 'mental health', 'medicine', 'clinical', 'epidemic', 'infection',
    'diabetes', 'surgery', 'drug', 'patients', 'public health'],
  culture: ['film', 'movie', 'music', 'album', 'festival', 'art', 'artist', 'book', 'author',
    'theatre', 'celebrity', 'actor', 'director', 'museum', 'fashion', 'cinema',
    'streaming', 'box office', 'concert', 'award'],
  sport: ['match', 'tournament', 'cricket', 'football', 'soccer', 'goal', 'world cup',
    'olympics', 'medal', 'championship', 'league', 'player', 'coach', 'wicket',
    'innings', 'striker', 'tennis', 'grand slam', 'fifa'],
};

export const CATEGORY_MAP = {
  politics: 'politics', world: 'politics', nation: 'politics', national: 'politics',
  election: 'politics', government: 'politics',
  war: 'conflict', conflict: 'conflict', military: 'conflict', defence: 'conflict', defense: 'conflict',
  business: 'business', economy: 'business', markets: 'business', finance: 'business', money: 'business',
  technology: 'tech', tech: 'tech', gadgets: 'tech',
  science: 'science', space: 'science',
  climate: 'climate', environment: 'climate', weather: 'climate',
  health: 'health', wellness: 'health', medicine: 'health',
  culture: 'culture', entertainment: 'culture', arts: 'culture', lifestyle: 'culture',
  film: 'culture', music: 'culture',
  sport: 'sport', sports: 'sport',
};
