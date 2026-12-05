/// Which legal document is shown on the Legal screen.
enum LegalKind { terms, privacy }

/// One titled paragraph section in Terms of Service or Privacy Policy.
class LegalSection {
  const LegalSection({required this.title, required this.body});

  final String title;
  final String body;
}
