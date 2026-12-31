import SmoothScroll from '@/components/SmoothScroll';
import Cursor from '@/components/Cursor';
import Nav from '@/components/Nav';
import EditorialHero from '@/components/EditorialHero';
import BentoGrid from '@/components/BentoGrid';
import Journey from '@/components/Journey';
import { Marquee, HorizontalCards, HowList, CitySection } from '@/components/Sections';
import SwipeDemo from '@/components/SwipeDemo';
import RoomieMatch from '@/components/RoomieMatch';
import LiquidCTA from '@/components/LiquidCTA';
import Footer from '@/components/Footer';

export default function Page() {
  return (
    <main>
      <SmoothScroll />
      <Cursor />
      <Nav />
      <EditorialHero />
      <BentoGrid />
      <Journey />
      <Marquee />
      <SwipeDemo />
      <RoomieMatch />
      <HorizontalCards />
      <HowList />
      <CitySection />
      <LiquidCTA />
      <Footer />
    </main>
  );
}
