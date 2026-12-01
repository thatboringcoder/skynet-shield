import 'connection_state.dart';

/// Witty, reassuring campus-aware quips from **Nyx** (the Stealth Chameleon)
/// so non-technical users enjoy a playful, stress-free experience.
class WordplayEngine {
  static const Map<ShieldPhase, List<String>> _quips = {
    ShieldPhase.disconnected: [
      'Uncloaked on campus Wi-Fi? Bold move. Tap the orb and let\'s vanish.',
      'Campus firewall is reading packets like a group chat. Ready to go ghost?',
      'Your traffic is currently wearing a neon hi-vis vest. Want the invisibility cloak?',
      'Nyx is caffeinated and ready to outsmart the Wi-Fi bouncer.',
      'Standing by. One tap and we disappear faster than free pizza in the dorms.',
    ],
    ShieldPhase.probing: [
      'Sniffing out campus booby-traps and nosy Wi-Fi login gates...',
      'Checking if the dean\'s firewall woke up grumpy today...',
      'Scanning the perimeter for packet sniffers...',
    ],
    ShieldPhase.connecting: [
      'Putting tiny tuxedos on your packets so Port 443 waves them into VIP...',
      'Convincing the campus router this is just a 400MB PDF on Thermodynamics...',
      'Teaching your Wi-Fi router a magic trick: now you see me, now you don\'t.',
      'Handshake in progress — blending seamlessly into normal web traffic...',
    ],
    ShieldPhase.mutating: [
      'Aha! Firewall locked the front door — Nyx is already in through the air vents.',
      'Plot twist! Shapeshifting browser disguise and hopping frequencies mid-flight...',
      'Slicing the TLS handshake into confetti so the firewall gets dizzy...',
      'Nice try, rogue security. Switching to backup stealth camouflage!',
    ],
    ShieldPhase.connected: [
      'Stealth level: Freshman at an 8 AM Friday lecture (100% unseen).',
      'What campus IT sees: boring HTTPS. What you get: the entire internet.',
      'Encrypted tighter than the grading curve in Organic Chemistry.',
      'Firewall status: thoroughly bamboozled. Browse in peace!',
      'Zero DNS leaks. Zero traces. You\'re officially a phantom on the wire.',
      'Shades on, cloak locked. Not even a breadcrumb left behind.',
    ],
    ShieldPhase.error: [
      'Whoa — the Wi-Fi bouncer stepped in front of the door. Hit my fix button below!',
      'Caught a snag! Good news: I already figured out why — tap the red card.',
      'Campus security tried a sneaky move. Tap my 1-click countermeasure!',
    ],
  };

  static String quipFor(ShieldPhase phase, int seed) {
    final list = _quips[phase] ?? _quips[ShieldPhase.disconnected]!;
    return list[seed.abs() % list.length];
  }

  static String friendlyButtonHeadline(ShieldPhase phase, bool hasProfile) {
    if (!hasProfile) return 'Load Your Access Pass First';
    switch (phase) {
      case ShieldPhase.disconnected:
        return 'Ready to Vanish';
      case ShieldPhase.probing:
        return 'Scouting Campus Wi-Fi...';
      case ShieldPhase.connecting:
        return 'Slipping Past the Firewall...';
      case ShieldPhase.mutating:
        return 'Shapeshifting Around Block...';
      case ShieldPhase.connected:
        return 'Ghost Mode Active';
      case ShieldPhase.error:
        return 'Hit a Roadblock';
    }
  }
}
