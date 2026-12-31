/// Who is using the app. Every method throws an ApiProblem with words to show.
abstract interface class Accounts {
  bool get signedIn;

  /// Finds out whether somebody signed in on this phone before.
  Future<void> restore();

  /// False when a new password must be chosen first.
  Future<bool> signIn(String email, String password);
  Future<void> firstPassword(String password);

  /// Sends a code by email, for somebody who forgot the password.
  Future<void> sendCode(String email);
  Future<void> newPassword(String email, String code, String password);
  Future<void> signOut();

  /// What the server wants to see with each question.
  Future<Map<String, String>> proof();
  Future<String?> accessToken();
}

/// For the samples: every email and password is right.
class SampleAccounts implements Accounts {
  @override
  bool signedIn = true;
  @override
  Future<void> restore() async {}
  @override
  Future<bool> signIn(String email, String password) async => signedIn = true;
  @override
  Future<void> firstPassword(String password) async => signedIn = true;
  @override
  Future<void> sendCode(String email) async {}
  @override
  Future<void> newPassword(String email, String code, String password) async {}
  @override
  Future<void> signOut() async => signedIn = false;
  @override
  Future<Map<String, String>> proof() async => const {};
  @override
  Future<String?> accessToken() async => null;
}

/// What a person still has to do before the app opens.
class Welcome {
  const Welcome({this.identity = false, this.terms = false, this.password = false,
      this.overdue = false, this.employeeId = ''});

  /// "Is this you?", the terms, and a password of their own.
  final bool identity, terms, password;

  /// The password cannot wait any longer.
  final bool overdue;
  final String employeeId;
}
