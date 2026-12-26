import { asset } from './site';

/** Everything below is sourced from the HOMIZI app (dippaun.github.io/homizi-app) and its repo.
 *  Listings and roommate profiles are EXAMPLES for the demo, not live inventory. */

export type Listing = {
  title: string; area: string; rent: number; kind: string; furnishing: string; distance: string;
  amenities: string[]; img: string; fromApp?: boolean;
};
export const SAMPLE_LISTINGS: Listing[] = [
  { title: '1 BHK flat in Navrangpura', area: 'Navrangpura, Ahmedabad', rent: 14000, kind: '1 BHK', furnishing: 'Semi-furnished', distance: '1.5 km to Navrangpura bus stand', amenities: ['Lift', 'Balcony', 'RO water'], img: asset('img/living_03.webp') },
  { title: 'Shared room near CEPT', area: 'University Area, Ahmedabad', rent: 7500, kind: 'Shared room', furnishing: 'Furnished', distance: '0.8 km to CEPT University', amenities: ['Wi-Fi', 'Tiffin nearby', 'Study desk'], img: asset('img/bed_01.webp') },
  { title: 'Studio in Vastrapur', area: 'Vastrapur, Ahmedabad', rent: 12000, kind: 'Studio', furnishing: 'Furnished', distance: '1 km to Vastrapur Lake', amenities: ['AC', 'Wi-Fi', 'Parking'], img: asset('img/living_01.webp'), fromApp: true },
  { title: 'Room in a 3 BHK, Bodakdev', area: 'Bodakdev, Ahmedabad', rent: 9500, kind: 'Private room', furnishing: 'Furnished', distance: '2 km to SG Highway', amenities: ['Attached bath', 'Washing machine', 'Cook'], img: asset('img/balcony_01.webp') },
  { title: 'Studio in Paldi', area: 'Paldi, Ahmedabad', rent: 15000, kind: 'Studio', furnishing: 'Furnished', distance: '1.2 km to Paldi BRTS', amenities: ['AC', 'Power backup', 'Lift'], img: asset('img/dining_01.webp'), fromApp: true },
  { title: '2 BHK flat in Satellite', area: 'Satellite, Ahmedabad', rent: 22000, kind: '2 BHK', furnishing: 'Unfurnished', distance: '0.6 km to Shivranjani', amenities: ['Society gym', 'Covered parking', '24×7 security'], img: asset('img/kitchen_amd.webp') },
];

export type Trait = 'sleep' | 'food' | 'clean' | 'pets' | 'smoke' | 'budget' | 'work';
export const TRAITS: { key: Trait; label: string; options: string[] }[] = [
  { key: 'sleep', label: 'Sleep', options: ['Early bird', 'Night owl', 'Flexible'] },
  { key: 'food', label: 'Food', options: ['Veg', 'Jain', 'Eggetarian', 'Non-veg'] },
  { key: 'clean', label: 'Cleanliness', options: ['Super tidy', 'Tidy-ish', 'Relaxed'] },
  { key: 'pets', label: 'Pets', options: ['Love pets', 'No pets'] },
  { key: 'smoke', label: 'Smoking', options: ['Never', 'Sometimes'] },
  { key: 'budget', label: 'Budget share', options: ['₹5–8k', '₹8–12k', '₹12k+'] },
  { key: 'work', label: 'Work', options: ['Work from home', 'Office', 'Student'] },
];
export type Prefs = Record<Trait, string>;
export type Roomie = { name: string; initials: string; tag: string; quote: string; prefs: Prefs; tone: string };
// Names and habits follow the app's demo roommate catalogue (lib/features/roommates/demo_catalog.dart).
export const ROOMIES: Roomie[] = [
  { name: 'Mira Shah', initials: 'MS', tag: 'Designer · Navrangpura', quote: 'A quiet weeknight and a clean kitchen.', tone: '#F47B0B',
    prefs: { sleep: 'Early bird', food: 'Veg', clean: 'Super tidy', pets: 'No pets', smoke: 'Never', budget: '₹8–12k', work: 'Office' } },
  { name: 'Isha Kulkarni', initials: 'IK', tag: 'Student · near CEPT', quote: 'Early mornings and home food.', tone: '#E43C1B',
    prefs: { sleep: 'Early bird', food: 'Jain', clean: 'Tidy-ish', pets: 'No pets', smoke: 'Never', budget: '₹5–8k', work: 'Student' } },
  { name: 'Dev Patil', initials: 'DP', tag: 'Developer · Bodakdev', quote: 'Late nights, a dog, and good chai.', tone: '#2D5C8A',
    prefs: { sleep: 'Night owl', food: 'Non-veg', clean: 'Relaxed', pets: 'Love pets', smoke: 'Never', budget: '₹12k+', work: 'Work from home' } },
  { name: 'Meera Joshi', initials: 'MJ', tag: 'Analyst · Satellite', quote: 'Clean shared spaces, weekend garba.', tone: '#2F7D5B',
    prefs: { sleep: 'Flexible', food: 'Veg', clean: 'Super tidy', pets: 'Love pets', smoke: 'Never', budget: '₹8–12k', work: 'Work from home' } },
];
const WEIGHT: Record<Trait, number> = { sleep: 16, food: 18, clean: 16, pets: 10, smoke: 16, budget: 14, work: 10 };
const NEAR: Partial<Record<Trait, string[][]>> = {
  sleep: [['Early bird', 'Flexible'], ['Night owl', 'Flexible']],
  food: [['Veg', 'Jain'], ['Veg', 'Eggetarian']],
  clean: [['Super tidy', 'Tidy-ish'], ['Tidy-ish', 'Relaxed']],
  budget: [['₹5–8k', '₹8–12k'], ['₹8–12k', '₹12k+']],
  work: [['Work from home', 'Student']],
};
export function compat(a: Partial<Prefs>, b: Prefs) {
  let score = 0, total = 0;
  (Object.keys(WEIGHT) as Trait[]).forEach((k) => {
    if (!a[k]) return;
    total += WEIGHT[k];
    if (a[k] === b[k]) score += WEIGHT[k];
    else if (NEAR[k]?.some((p) => p.includes(a[k]!) && p.includes(b[k]))) score += WEIGHT[k] * 0.55;
  });
  return total ? Math.round(52 + (score / total) * 47) : 0;
}

export const HOW = [
  { n: '01', t: 'Find Your Roomie', s: 'People who fit — scored on your lifestyle priorities.', img: asset('img/roomies.jpg') },
  { n: '02', t: 'Search Properties', s: 'Rooms, PG beds and 1–3 BHK flats nearby, by locality or office commute.', img: asset('img/exterior_01.webp') },
  { n: '03', t: 'Swipe & Match', s: 'Right to like, left to pass. A match happens only when both sides say yes.', img: asset('img/living_01.webp') },
  { n: '04', t: 'Chat Safely', s: 'In-app chat blocks contact sharing; numbers stay hidden until you both consent.', img: asset('img/scene_2.jpg') },
  { n: '05', t: 'Post Your Property', s: 'Owners, hosts and brokers list a home with a guided wizard and an identity check.', img: asset('img/balcony_01.webp') },
  { n: '06', t: 'Create Your Profile', s: 'Tell HOMIZI your budget, move-in date and must-haves once.', img: asset('img/scene_3.jpg') },
];

export const AREAS = ['Vastrapur', 'Paldi', 'Navrangpura', 'Satellite', 'Bodakdev', 'Prahlad Nagar', 'Thaltej', 'Maninagar', 'University Area', 'Gota'];
