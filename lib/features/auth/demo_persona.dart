import 'package:homizi/features/account/auth_contact.dart';
import 'package:homizi/features/auth/demo_login.dart';

/// One seeded person who already has a profile and some real rows.
///
/// The list is the accounts that existed on staging with a completed profile
/// and at least one listing, roommate post, seeker post, like, or chat.
/// Empty mailboxes are not here. Signing in does not create a user.
class DemoPersona {
  const DemoPersona({
    required this.name,
    required this.email,
    required this.role,
    required this.city,
    this.phoneE164,
  });

  final String name;
  final String email;
  final String role;
  final String city;

  /// Set only when that phone is already stored for this person.
  final String? phoneE164;
}

/// Seeded accounts the testing build can open with [demoLoginCode].
///
/// `demo@homizi.in` is not in this list. That address still starts a fresh
/// profile. Personal mailboxes are not in this list.
const List<DemoPersona> demoPersonas = [
  DemoPersona(
    name: 'Aarav Malik',
    email: 'roommate-020@example.test',
    role: 'roommate',
    city: 'Delhi NCR',
  ),
  DemoPersona(
    name: 'Aditya Kulkarni',
    email: 'aditya.kulkarni@seed.homizi.test',
    role: 'tenant',
    city: 'Pune',
  ),
  DemoPersona(
    name: 'Aisha Rahman',
    email: 'roommate-012@example.test',
    role: 'roommate',
    city: 'Bengaluru',
  ),
  DemoPersona(
    name: 'Ananya Iyer',
    email: 'ananya.iyer@seed.homizi.test',
    role: 'tenant',
    city: 'Bengaluru',
  ),
  DemoPersona(
    name: 'Anika Reddy',
    email: 'roommate-023@example.test',
    role: 'roommate',
    city: 'Hyderabad',
  ),
  DemoPersona(
    name: 'Arjun Reddy',
    email: 'arjun.reddy@seed.homizi.test',
    role: 'tenant',
    city: 'Hyderabad',
  ),
  DemoPersona(
    name: 'Asha V.',
    email: 'seed-host@example.test',
    role: 'host',
    city: 'Ahmedabad, Bengaluru, Chennai, Delhi NCR, Hyderabad, Mumbai, Pune',
  ),
  DemoPersona(
    name: 'Closed Tenant',
    email: 'roommate-098@example.test',
    role: 'tenant',
    city: 'Bengaluru',
  ),
  DemoPersona(
    name: 'Dev Patel',
    email: 'dev.patel@seed.homizi.test',
    role: 'tenant',
    city: 'Ahmedabad',
  ),
  DemoPersona(
    name: 'Dev Patil',
    email: 'roommate-018@example.test',
    role: 'roommate',
    city: 'Pune',
  ),
  DemoPersona(
    name: 'Diya Kapoor',
    email: 'diya.kapoor@seed.homizi.test',
    role: 'tenant',
    city: 'Delhi NCR',
  ),
  DemoPersona(
    name: 'Diya Krishnan',
    email: 'roommate-025@example.test',
    role: 'roommate',
    city: 'Hyderabad',
  ),
  DemoPersona(
    name: 'Farhan Qureshi',
    email: 'farhan.qureshi@seed.homizi.test',
    role: 'broker',
    city: 'Mumbai, Pune',
    phoneE164: '+919812340022',
  ),
  DemoPersona(
    name: 'Fatima Sheikh',
    email: 'fatima.sheikh@seed.homizi.test',
    role: 'tenant',
    city: 'Delhi NCR',
  ),
  DemoPersona(
    name: 'Harsh Agarwal',
    email: 'harsh.agarwal@seed.homizi.test',
    role: 'roommate',
    city: 'Ahmedabad',
  ),
  DemoPersona(
    name: 'Het Shah',
    email: 'roommate-026@example.test',
    role: 'roommate',
    city: 'Ahmedabad',
  ),
  DemoPersona(
    name: 'Hidden Seeker',
    email: 'roommate-099@example.test',
    role: 'roommate',
    city: 'Bengaluru',
  ),
  DemoPersona(
    name: 'Isha Kulkarni',
    email: 'roommate-017@example.test',
    role: 'roommate',
    city: 'Pune',
  ),
  DemoPersona(
    name: 'Ishita Banerjee',
    email: 'ishita.banerjee@seed.homizi.test',
    role: 'roommate',
    city: 'Pune',
  ),
  DemoPersona(
    name: 'Jay Mehta',
    email: 'roommate-028@example.test',
    role: 'roommate',
    city: 'Ahmedabad',
  ),
  DemoPersona(
    name: 'Kabir Rao',
    email: 'roommate-013@example.test',
    role: 'roommate',
    city: 'Bengaluru',
  ),
  DemoPersona(
    name: 'Kabir Singh',
    email: 'kabir.singh@seed.homizi.test',
    role: 'roommate',
    city: 'Delhi NCR',
  ),
  DemoPersona(
    name: 'Lavanya Reddy',
    email: 'lavanya.reddy@seed.homizi.test',
    role: 'tenant',
    city: 'Hyderabad',
  ),
  DemoPersona(
    name: 'Leela Menon',
    email: 'roommate-032@example.test',
    role: 'tenant',
    city: 'Pune',
  ),
  DemoPersona(
    name: 'Meenal Deshpande',
    email: 'meenal.deshpande@seed.homizi.test',
    role: 'broker',
    city: 'Bengaluru, Hyderabad',
    phoneE164: '+919812340011',
  ),
  DemoPersona(
    name: 'Meera Joshi',
    email: 'roommate-019@example.test',
    role: 'roommate',
    city: 'Pune',
  ),
  DemoPersona(
    name: 'Meera Krishnan',
    email: 'meera.krishnan@seed.homizi.test',
    role: 'roommate',
    city: 'Bengaluru',
  ),
  DemoPersona(
    name: 'Mira Shah',
    email: 'roommate-011@example.test',
    role: 'roommate',
    city: 'Bengaluru',
  ),
  DemoPersona(
    name: 'Neel Kapoor',
    email: 'roommate-016@example.test',
    role: 'roommate',
    city: 'Mumbai',
  ),
  DemoPersona(
    name: 'Neelam Chopra',
    email: 'neelam.chopra@seed.homizi.test',
    role: 'tenant',
    city: 'Mumbai',
  ),
  DemoPersona(
    name: 'Nikhil Rao',
    email: 'nikhil.rao@seed.homizi.test',
    role: 'roommate',
    city: 'Bengaluru',
  ),
  DemoPersona(
    name: 'Nisha Patel',
    email: 'roommate-027@example.test',
    role: 'roommate',
    city: 'Ahmedabad',
  ),
  DemoPersona(
    name: 'Omar Farooq',
    email: 'roommate-031@example.test',
    role: 'roommate',
    city: 'Hyderabad',
  ),
  DemoPersona(
    name: 'Pooja Desai',
    email: 'roommate-029@example.test',
    role: 'roommate',
    city: 'Ahmedabad',
  ),
  DemoPersona(
    name: 'Priya Nair',
    email: 'priya.nair@seed.homizi.test',
    role: 'tenant',
    city: 'Pune',
  ),
  DemoPersona(
    name: 'Priya Nair',
    email: 'roommate-021@example.test',
    role: 'roommate',
    city: 'Delhi NCR',
  ),
  DemoPersona(
    name: 'Rahul Verma',
    email: 'roommate-022@example.test',
    role: 'roommate',
    city: 'Delhi NCR',
  ),
  DemoPersona(
    name: 'Ritika Shah',
    email: 'ritika.shah@seed.homizi.test',
    role: 'broker',
    city: 'Ahmedabad, Delhi NCR',
    phoneE164: '+919812340033',
  ),
  DemoPersona(
    name: 'Rohan Mehta',
    email: 'rohan.mehta@seed.homizi.test',
    role: 'roommate',
    city: 'Mumbai',
  ),
  DemoPersona(
    name: 'Rohan Mehta',
    email: 'roommate-014@example.test',
    role: 'roommate',
    city: 'Mumbai',
  ),
  DemoPersona(
    name: 'Sana Qureshi',
    email: 'roommate-015@example.test',
    role: 'roommate',
    city: 'Mumbai',
  ),
  DemoPersona(
    name: 'Sana Qureshi',
    email: 'sana.qureshi@seed.homizi.test',
    role: 'tenant',
    city: 'Hyderabad',
  ),
  DemoPersona(
    name: 'Tara Iyer',
    email: 'roommate-030@example.test',
    role: 'tenant',
    city: 'Bengaluru',
  ),
  DemoPersona(
    name: 'Varun Rao',
    email: 'roommate-024@example.test',
    role: 'roommate',
    city: 'Hyderabad',
  ),
  DemoPersona(
    name: 'Vikram Joshi',
    email: 'vikram.joshi@seed.homizi.test',
    role: 'tenant',
    city: 'Mumbai',
  ),
];

/// The seeded person for [raw], matched on email or an already stored phone.
DemoPersona? demoPersonaForContact(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  final lower = trimmed.toLowerCase();
  for (final persona in demoPersonas) {
    if (persona.email == lower) {
      return persona;
    }
  }
  final phone = parseAuthContact(trimmed)?.phoneE164;
  if (phone == null) {
    return null;
  }
  for (final persona in demoPersonas) {
    if (persona.phoneE164 == phone) {
      return persona;
    }
  }
  return null;
}

/// True when [contact] is a seeded person and [code] is [demoLoginCode].
///
/// The build flag is checked by the caller. This does not create an account.
bool isDemoPersonaAttempt(String contact, String code) {
  return demoPersonaForContact(contact) != null && code.trim() == demoLoginCode;
}
