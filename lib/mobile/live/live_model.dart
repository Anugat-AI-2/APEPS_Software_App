import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../accounts.dart';
import '../dates.dart';
import '../jobs.dart';
import '../../app_config.dart';
import '../kit.dart' show Choice, leaveNames, roleName;
import '../lead_widgets.dart' show Wishes;
import '../pictures.dart' show PersonAvatar;
import '../roles.dart';
import '../sample_data.dart';
import '../store.dart';
import '../task_words.dart';
import '../theme.dart';
import 'accounts.dart';
import 'api.dart';
import 'device.dart';
import 'places.dart';
import 'push.dart';

typedef _Row = Json;

/// The same pages with a server behind them. Nothing here is made up: what
/// the server does not send is not shown.
class LiveModel extends SampleModel {
  LiveModel(this.api, this.signIns,
      {this.camera = photoWithPlace, this.files = pdfFromPhone, this.accounts, this.memory,
      this.messages}) {
    api.signIn = signIns[role] ?? const {};
    if (accounts case final people?) {
      api
        ..proof = people.proof
        ..onSignedOut = signOut;
      if (!people.signedIn) return;
    }
    refresh();
  }

  /// Built with `--dart-define-from-file`: the server's address, and either the
  /// company's sign-in or, on a test server, who each role signs in as.
  static Future<LiveModel?> fromBuild() async {
    const server = String.fromEnvironment('APEPS_SERVER');
    const people = String.fromEnvironment('APEPS_SIGN_INS', defaultValue: '{}');
    const pool = String.fromEnvironment('APEPS_SIGN_IN_POOL');
    const client = String.fromEnvironment('APEPS_SIGN_IN_CLIENT');
    const at = String.fromEnvironment('APEPS_SIGN_IN_SERVER');
    if (server.isEmpty) return null;
    final memory = await SharedPreferences.getInstance();
    final accounts = pool.isEmpty
        ? null
        : CompanyAccounts(pool, client, memory, endpoint: at.isEmpty ? null : at);
    await accounts?.restore();
    final all = jsonDecode(people) as _Row;
    return LiveModel(Api(server), {
      for (final r in AppRole.values)
        if (all[r.name] case final Map<String, dynamic> h) r: h.cast<String, String>(),
    },
        accounts: accounts,
        memory: memory,
        messages: accounts == null ? null : PhoneMessages());
  }

  // ---- Who is using the app ----

  @override
  final Accounts? accounts;

  /// What this phone remembers. Null in tests.
  final SharedPreferences? memory;
  @override
  bool get canViewAs => accounts == null;
  @override
  TestRoom? get testRoom => _room;
  TestRoom? _room;

  /// Looks through another test account's eyes. The server allows it only to
  /// testers, only for test accounts, and checks it on every request.
  @override
  Future<String?> switchTo(String id) async {
    final wrong = await _ask(() => api.post('/test-env/act-as', {'userId': id}));
    if (wrong == null) await _lookAs(id);
    return wrong;
  }

  /// Not kept on the phone: a fresh start is always as oneself.
  @override
  Future<void> backToMe() => _lookAs(null);

  Future<void> _lookAs(String? id) async {
    _load++;
    _forget();
    api.actAs = id;
    openTab(0);
  }

  @override
  bool get waitsForRole => _noRole;
  bool _noRole = false, _welcomed = false;
  String _me = '', _terms = '';

  /// What is still open for this person. True when the pages can load.
  Future<bool> _greet(int mine) async {
    final [steps, me] =
        await Future.wait([api.get('/auth/onboarding'), api.get('/auth/me')]);
    if (mine != _load) return false;
    _me = me['userId'] as String;
    _terms = '${steps['termsVersion']}';
    _now
      ..name = me['name'] as String
      ..place = textOf(me['location']);
    if (accounts != null) {
      final now = AppRole.fromCode('${me['role'] ?? ''}');
      _noRole = now == null;
      role = now ?? AppRole.staff;
    }
    final test = me['test'] as Map?;
    final by = test?['actedBy'] as Map?;
    var version = '';
    if (test?['isTest'] == true) {
      try {
        final now = await api.get('/releases/mine');
        if (now is Map) version = textOf(now['testing'] ?? now['live']);
      } on ApiProblem {
        // The strip is as useful without it.
      }
      if (mine != _load) return false;
    }
    _room = test?['isTest'] != true
        ? null
        : TestRoom(maySwitch: test!['kind'] == 'staff', actingFor: by?['name'] as String?,
            version: version);
    final needs = Welcome(
        identity: steps['identityConfirmed'] != true,
        terms: steps['termsAccepted'] != true,
        // Nobody chooses a password for somebody else.
        password: accounts != null && by == null && steps['passwordPending'] == true,
        overdue: steps['passwordOverdue'] == true,
        employeeId: textOf(me['employeeId']));
    // Somebody with several dealerships goes on where they were.
    if (api.unit == null) {
      if (memory?.getStringList('apeps.unit.$_me') case [final id, final name]) {
        api.unit = id;
        workplace = name;
      }
    }
    guidesDone.addAll(memory?.getStringList('apeps.guides.$_me') ?? const []);
    guideCardHidden = memory?.getBool('apeps.noguide.$_me') ?? false;
    final newHere = accounts != null && by == null && memory?.getBool('apeps.welcomed.$_me') != true;
    if (needs.identity || needs.terms || needs.password || newHere) {
      // Kept as it was when the pages are already open.
      welcome ??= needs;
      return false;
    }
    if (!_noRole) _listenForMessages();
    return _welcomed = !_noRole;
  }

  /// Null on a test server, where one phone is many people.
  final PhoneMessages? messages;
  String _phone = '', _phoneOf = '';

  void _listenForMessages() {
    // This phone's messages stay with the person who really signed in.
    if (_phoneOf == _me || api.actAs != null) return;
    _phoneOf = _me;
    messages?.start(onAddress: _messagesHere, onTap: openFromMessage, onArrived: refresh);
  }

  /// Tells the server which phone to send this person's messages to.
  Future<void> _messagesHere(String phone) async {
    _phone = phone;
    if (accounts?.signedIn != true || api.actAs != null) return;
    // Work goes on without it. It is tried again the next time the app opens.
    await _ask(() => api.messagesTo(phone));
  }

  Future<String?> _ask(Future<void> Function() work) async {
    try {
      await work();
      return null;
    } on ApiProblem catch (e) {
      return e.text;
    }
  }

  @override
  Future<String?> welcomeStep(String step) => _ask(() => api.post('/auth/onboarding',
      {'step': step, if (step == 'terms') 'termsVersion': _terms}));

  @override
  void finishWelcome() {
    memory?.setBool('apeps.welcomed.$_me', true);
    super.finishWelcome();
    refresh();
  }

  @override
  Future<String?> notMe() async {
    final wrong = await _ask(() => api.post('/auth/onboarding/not-me'));
    if (wrong == null) await signOut();
    return wrong;
  }

  @override
  Future<String?> changePassword(String now, String next) => _ask(() async =>
      api.post('/auth/password', {
        'accessToken': await accounts?.accessToken(),
        'currentPassword': now,
        'newPassword': next,
      }));

  @override
  void finishGuide(String id) {
    super.finishGuide(id);
    memory?.setStringList('apeps.guides.$_me', guidesDone.toList());
  }

  @override
  void hideGuideCard() {
    super.hideGuideCard();
    memory?.setBool('apeps.noguide.$_me', true);
  }

  @override
  int? get picture =>
      _me.isEmpty ? null : memory?.getInt('apeps.picture.$_me') ?? PersonAvatar.first(_me);
  @override
  void choosePicture(int? picture) {
    picture == null
        ? memory?.remove('apeps.picture.$_me')
        : memory?.setInt('apeps.picture.$_me', picture);
    notifyListeners();
  }

  @override
  String webPage(String name) => '${AppConfig.prodWebUrl}/$name';
  @override
  Future<bool> allow(String what) => allowOnPhone(what);
  @override
  Future<String?> listen(ValueChanged<String> soFar) => listenOnPhone(soFar);

  final _voice = PhoneVoice();
  @override
  Future<bool> readAloud(String text) => _voice.read(text);
  @override
  Future<void> stopReading() => _voice.stop();

  @override
  void signedInNow() {
    super.signedInNow();
    refresh();
  }

  @override
  Future<void> signOut() async {
    if (accounts == null || !accounts!.signedIn) return;
    api.actAs = null;
    _room = null;
    if (_phone.isNotEmpty) {
      // The next person on this phone must not get this one's messages.
      final phone = _phone;
      _phone = '';
      await _ask(() => api.noMessagesTo(phone));
    }
    _phoneOf = '';
    // Nothing of this person may show up for the next one.
    _load++;
    _forget();
    guidesDone.clear();
    await super.signOut();
  }

  @override
  bool get placesToChoose => _now.places.length > 1;
  @override
  Future<List<Choice<String>>> workplaces() async => [
        for (final (id, name) in _now.places)
          Choice(id, name, '', id.isEmpty ? Icons.apartment_rounded : Icons.storefront_rounded),
      ];
  @override
  void workAt(String? id, String name) {
    api.unit = id;
    workplace = id == null ? null : name;
    id == null
        ? memory?.remove('apeps.unit.$_me')
        : memory?.setStringList('apeps.unit.$_me', [id, name]);
    refresh();
  }

  void _forget() {
    api.unit = workplace = null;
    _now = _Loaded();
    _settled.clear();
    leaveAsked.clear();
    _welcomed = _noRole = touring = false;
    welcome = null;
    _problem = null;
  }

  final Api api;
  @override
  Store get store => api;
  @override
  Future<String?> send(Future<void> Function(Store) work) => _save(() => work(api));
  @override
  bool may(String what) => _now.may.contains(what);
  @override
  int get unread => _now.unread;
  final Map<AppRole, Map<String, String>> signIns;
  final Future<VisitPhoto?> Function() camera;
  final Future<PdfFile?> Function() files;

  _Loaded _now = _Loaded();
  final List<WorkItem> _settled = [];
  int _load = 0, _waiting = 0;
  bool _sending = false, _closed = false;
  String? _problem;

  @override
  bool get isLive => true;
  @override
  bool get ready => _now.ready;
  @override
  bool get busy => _waiting > 0;
  @override
  String? get problem => _problem;
  @override
  String get person => _now.name;
  @override
  String get personId => _me;
  @override
  String get place => _now.place;
  @override
  double? get leaveLeft => _now.leaveLeft;
  @override
  List<Staff> get team => _now.team;
  @override
  Map<String, int> get prices => _now.prices;
  @override
  List<Period> get numbers => _now.numbers;
  @override
  List<Lead> get leads => _now.leads;
  @override
  List<Lead> get lostLeads => _now.lost;
  @override
  List<Quote> get quotes => _now.quotes;
  @override
  List<Deal> get deals => _now.deals;
  @override
  List<TaskItem> get tasks => _now.tasks;
  @override
  List<DayEvent> get events => _now.events;
  @override
  List<WorkItem> get allWork => [..._now.work, ..._settled];
  @override
  WorkItem itemFor(Quote q) => _now.work.firstWhere((w) => w.job == q);
  @override
  Lead leadNow(Lead l) =>
      [...leads, ...lostLeads].where((x) => (x as LiveLead).id == (l as LiveLead).id).firstOrNull ?? l;

  @override
  void dispose() {
    _closed = true;
    api.close();
    super.dispose();
  }

  void _tell() {
    if (!_closed) notifyListeners();
  }

  @override
  void viewAs(AppRole r) {
    _load++;
    _forget();
    api.signIn = signIns[r] ?? const {};
    super.viewAs(r);
    refresh();
  }

  @override
  void openTab(int index) {
    super.openTab(index);
    refresh();
  }

  @override
  Future<void> refresh() async {
    final mine = ++_load;
    _waiting++;
    _problem = null;
    // Told after the frame that asked for it.
    await Future<void>.delayed(Duration.zero);
    _tell();
    try {
      if (!_welcomed && !await _greet(mine)) return;
      final fresh = await _Loader(this, _now.names).run();
      // Somebody else may be looking by now.
      if (mine == _load) {
        _now = fresh;
        saves++;
      }
    } on ApiProblem catch (e) {
      if (mine == _load) _problem = e.text;
      // A dealership that was taken away must not lock them out.
      if (mine == _load && e.status == 403 && api.unit != null) workAt(null, '');
    } finally {
      _waiting--;
      _tell();
    }
  }

  /// Sends one thing, then loads everything it may have changed.
  Future<String?> _save(Future<void> Function() send) async {
    if (_sending) return 'Still saving. Please wait a moment.';
    _sending = true;
    _waiting++;
    _tell();
    try {
      await send();
      await refresh();
      return null;
    } on ApiProblem catch (e) {
      return e.text;
    } finally {
      _sending = false;
      _waiting--;
      _tell();
    }
  }

  // ---- Visits ----

  @override
  Future<VisitPhoto?> takePhoto() => camera();
  @override
  Future<PdfFile?> choosePdf(String customer) => files();
  @override
  Future<SitePlace> hereNow() async {
    final here = await placeNow();
    // Without an answer from the map the point alone still works.
    return await addressAt(here.latitude, here.longitude) ?? here;
  }

  @override
  Future<SitePlace> placeAt(double latitude, double longitude) async =>
      await addressAt(latitude, longitude) ??
      (throw const ApiProblem('The map found nothing at that point. Check the numbers, or try again.'));
  @override
  Future<List<SitePlace>> findPlaces(String words) => findOnMap(words);
  @override
  Future<PaperFile?> chooseList() => listFromPhone();
  @override
  Future<bool> keepFile(String name, Uint8List bytes) => keepOnPhone(name, bytes);
  @override
  Future<PaperFile?> choosePaper(String from, String name) => paperFromPhone(from);

  @override
  Future<String?> photoOf(VisitProof proof) async => proof.photoKey == null
      ? null
      : (await api.post('/media/presign-download', {'objectKey': proof.photoKey}))[
          'downloadUrl'] as String;

  @override
  Future<String?> bookVisit(Lead l, DateTime day, int minutes, {String about = ''}) =>
      _save(() => _plan(l as LiveLead, day, clock(minutes ~/ 60, minutes % 60), about));

  /// Books the new day first. If that is refused, the old visit still stands.
  @override
  Future<String?> moveVisit(Lead l, DayEvent old, DateTime day, int minutes,
          {String about = ''}) =>
      _save(() async {
        final time = clock(minutes ~/ 60, minutes % 60);
        await _plan(l as LiveLead, day, time, about);
        try {
          await api.post('/sales/visits/${old.visit}/cancel',
              {'reason': 'Rescheduled to ${_iso(day)} ${time.toUpperCase()}'});
        } on ApiProblem catch (e) {
          throw ApiProblem('The new day is booked, but the old visit is still there. ${e.text}');
        }
      });

  Future<String> _plan(LiveLead l, DateTime day, [String? time, String about = '']) async =>
      (await api.post('/sales/leads/${l.id}/visits/plan', {
        'scheduledFor': _iso(day),
        'scheduledTime': time?.toUpperCase(),
        'comments': about.isEmpty ? null : about,
      }))['id'] as String;

  @override
  Future<String?> visitLogged(Lead l, VisitReport details,
          {required bool wantsQuotation,
          required List<(String, String)> report}) =>
      _save(() async {
        final lead = l as LiveLead, photo = details.photo;
        final key = await api.upload('visit-photo', 'image/jpeg', photo.bytes!);
        // A visit that was sent back, or was never booked, is booked for now.
        final visit = lead.bookedVisit ?? await _plan(lead, SampleModel.today);
        final report = {
          if (details.met.isNotEmpty) 'personMet': details.met,
          // The server keeps no separate answer for "How did it go?".
          'remarks': [details.result, if (details.note.isNotEmpty) details.note].join('. '),
          if (details.nextVisit != null) 'nextVisitDate': _iso(details.nextVisit!),
          ...machinesSaid(details.wishes),
          'temperature': details.interest,
        };
        await api.post('/sales/leads/${lead.id}/visits', {
          'visitId': visit,
          'latitude': photo.latitude,
          'longitude': photo.longitude,
          'accuracyMeters': photo.accuracy,
          'photoObjectKey': key,
          // The server takes this with the first visit only. See below.
          if (!lead.visited) 'temperature': details.interest,
          // The website writes the same into the visit: the server has no
          // boxes of its own for the phone, the site and how many.
          'comments': [
            if (details.met.isNotEmpty)
              'Met: ${details.met}${details.phone.isEmpty ? '' : ' (${details.phone})'}',
            if (details.site.isNotEmpty) 'Site: ${details.site}',
            if (details.wishes.isNotEmpty)
              'Machines: ${[for (final w in details.wishes.entries) Wishes.say(w.key, w.value)].join(', ')}',
            if (details.nextVisit != null) 'Next visit: ${shortDate(details.nextVisit!)}',
            if (lead.visited) 'Interest: ${details.interest}',
          ].join(' · '),
          'report': report,
        });
        if (lead.visited) {
          // The visit is saved by now, and its note says the same. Sending it
          // all again would only be refused.
          try {
            await api.post('/sales/visits/$visit/report', report);
          } on ApiProblem catch (_) {}
        }
      });

  @override
  Map<String, dynamic> machinesSaid(Map<String, (int, int?)> wishes) {
    final kinds = {for (final m in wishes.keys) ?_now.kinds[m]};
    return {
      if (kinds.isNotEmpty) 'interestedInCategory': kinds.join(', '),
      'machineInterests': [
        for (final w in wishes.entries)
          if (_now.modelIds[w.key] case final id?)
            {'modelId': id, 'quantity': w.value.$1, 'expectedPrice': ?w.value.$2},
      ],
    };
  }

  // ---- Quotations ----

  _Row _quoteBody(Quote q) => {
        'customerGstin': q.gstin,
        'customerPan': q.pan,
        'items': [
          for (final l in q.lines)
            {'modelId': _now.modelIds[l.model], 'quantity': l.count, 'basicPrice': l.price},
        ],
        'gstPercent': q.gst,
        'tcsPercent': q.tcs,
        'registeredBy': q.registeredByUs ? 'Hiralal' : 'Customer',
        'registrationRto': q.rto.isEmpty ? null : q.rto,
        'insuranceIncluded': q.insurance == null,
        'insuranceAmount': q.insurance,
        'focItems': q.extras.isEmpty ? null : q.extras,
        'deliverySite': q.site,
      };

  @override
  Future<({num? gst, int? insurance})> usualPrices(String machine) async {
    final id = _now.modelIds[machine];
    if (id == null) return (gst: null, insurance: null);
    final p = await api.get('/sales/products/$id/quote-pricing') as _Row;
    return (gst: p['gstPercent'] as num?,
        insurance: ((p['price'] as Map?)?['insuranceAmount'] as num?)?.round());
  }

  @override
  Future<String?> quotationAsked(Lead l, Quote q) => _save(() => api.post(
      '/sales/leads/${(l as LiveLead).id}/quotations',
      {..._quoteBody(q), 'note': q.note.isEmpty ? null : q.note}));

  @override
  Future<String?> quotationReady(WorkItem item, Quote q, PdfFile pdf) =>
      _save(() async {
        final key = await api.upload('quotation-pdf', 'application/pdf', pdf.bytes!);
        await api.post('/sales/quotations/${(q as LiveQuote).id}/draft',
            {..._quoteBody(q), 'pdfObjectKey': key});
      });

  @override
  Quote? quoteOf(Lead l) =>
      quotes.where((q) => (q as LiveQuote).leadId == (l as LiveLead).id).firstOrNull;

  @override
  Future<String?> quotationShared(Lead l) => _save(() => api
      .post('/sales/quotations/${(quoteOf(l)! as LiveQuote).id}/share'));

  @override
  Future<String?> agreePrice(Lead l) => _save(() => api
      .post('/sales/quotations/${(quoteOf(l)! as LiveQuote).id}/finalize'));

  @override
  Future<String?> handOver(Lead l, {int? amount, DateTime? day}) =>
      _save(() => api.post('/sales/leads/${l.id}/deal-done', {
            'route': amount == null ? 'bank' : 'advance',
            'expectedAmount': amount,
            'expectedDate': day == null ? null : _iso(day),
          }));

  @override
  Future<String?> addBankOrder(Lead l, PdfFile order) => _save(() async {
        final key = await api.upload('bank-po', 'application/pdf', order.bytes!);
        await api.post('/sales/leads/${l.id}/finance/bank-po', {'poObjectKey': key});
      });

  @override
  Future<String?> loseLead(Lead l, String why) =>
      _save(() => api.post('/sales/leads/${l.id}/close-lost', {'reason': why}));

  // ---- Decisions, leave, attendance, tasks ----

  @override
  Future<String?> decide(WorkItem item, bool yes, String result,
          [String reason = '']) =>
      _save(() async {
        await item.send!(yes, reason);
        item.result = result;
        _settled.add(item);
      });

  @override
  Future<String?> askLeave(String kind, DateTime first, int count, String why) =>
      _save(() => api.post('/hr/leave-requests', {
            'startDate': _iso(first),
            'endDate': _iso(DateTime(first.year, first.month, first.day + count - 1)),
            'reason': why,
            'leaveType':
                leaveNames.entries.firstWhere((e) => e.value == kind).key,
          }));

  @override
  Future<String?> openCheckedPaper(String id) => _openFile(
      'paper', () => api.get('/hr/onboarding/documents/$id/download-url'));

  @override
  Future<String?> openPaper(JoiningPapers of, String paper) => _openFile(paper,
      () => api.get(
          '/hr/onboarding/documents/${(of as LivePapers).ids[paper]}/download-url'));

  @override
  DayMark? markOn(int daysAgo, String person) =>
      _now.marks[person]?[_iso(SampleModel.inDays(-daysAgo))];

  @override
  Future<String?> openDay(int daysAgo) async {
    final day = SampleModel.inDays(-daysAgo);
    if (_now.months.contains(_month(day))) return null;
    try {
      await _loadMonth(_now, day);
      return null;
    } on ApiProblem catch (e) {
      return e.text;
    }
  }

  /// The server gives one person's month at a time.
  Future<void> _loadMonth(_Loaded to, DateTime day) async {
    await Future.wait([
      for (final s in to.team)
        api
            .get('/hr/attendance?employeeId=${s.id}&year=${day.year}&month=${day.month}')
            .then((days) => (to.marks[s.key] ??= {}).addAll(_marksIn(days as List))),
    ]);
    to.months.add(_month(day));
  }

  @override
  Future<String?> saveMarks(int daysAgo, Map<String, DayMark> marks) =>
      _save(() => api.post('/hr/attendance/mark-bulk', {
            'workDate': _iso(SampleModel.inDays(-daysAgo)),
            'marks': [
              for (final e in marks.entries)
                {'employeeId': e.key, 'absenceCode': _markCodes[e.value]},
            ],
          }));

  /// Your own task closes. One from somebody else goes back to them to check.
  @override
  Future<String?> toggleTask(TaskItem t) async {
    final task = t as LiveTask;
    if (task.done) {
      return task.status == 'in_review'
          ? 'The person who gave you this is checking it.'
          : 'This task is closed.';
    }
    Future<_Row> to(String status) async => await api.patch(
        '/tasks/${task.id}/status',
        {'status': status, 'confirmComplete': status == 'closed' ? true : null}) as _Row;
    return _save(() async {
      if (task.canClose) {
        await to('closed');
        return;
      }
      if (task.status != 'in_progress') await to('in_progress');
      await to('in_review');
    });
  }

  // ---- What Home shows ----

  @override
  List<Stat> get stats {
    const blue = AppColors.blue, green = AppColors.green;
    int sum(String key) =>
        _now.targets.fold(0, (s, t) => s + (t[key] as num).toInt());
    Stat aim(String name, String done, String goal, Color color, String note) =>
        Stat(name, '${sum(done)}', sum(goal) == 0 ? '' : ' / ${sum(goal)}',
            share(sum(done), sum(goal)), color, note, AppPage.sales);
    return switch (role) {
      AppRole.salesManager => [
          aim('Visits', 'achievedVisits', 'visitsTarget', blue,
              visitsWaiting == 0 ? 'this month' : '$visitsWaiting waiting'),
          aim('Sold', 'achievedUnits', 'unitsTarget', green, 'this month'),
          taskStat,
        ],
      AppRole.coordinator => [
          leftStat('Quotations', AppPage.quotations),
          Stat('Finished', '${quotes.where((q) => q.status != QuoteStatus.asked).length}',
              ' / ${quotes.length}',
              share(quotes.where((q) => q.status != QuoteStatus.asked).length,
                  quotes.length),
              green, 'quotations', AppPage.quotations),
          taskStat,
        ],
      AppRole.gmSales => [
          leftStat('Approvals', AppPage.approvals),
          aim('Sold', 'achievedUnits', 'unitsTarget', green, 'team, this month'),
          aim('Visits', 'achievedVisits', 'visitsTarget', AppColors.amber,
              'team, this month'),
        ],
      AppRole.finance || AppRole.financeStaff => [
          leftStat('Payments', AppPage.payments),
          Stat('To come', shortRupees(deals.fold<num>(0, (s, d) => s + d.left)), '',
              share(deals.fold<num>(0, (s, d) => s + d.received),
                  deals.fold<num>(0, (s, d) => s + d.price)),
              green, '${deals.length} deals', AppPage.payments),
          taskStat,
        ],
      AppRole.hr || AppRole.staff || AppRole.admin => super.stats,
      AppRole.ceo => [
          Stat('Sales', '₹${_two(_now.wonCr)}', ' Cr', _now.wonCr > 0 ? 1 : 0,
              green, 'this month', AppPage.analytics),
          Stat('Sold', '${_now.won}', _now.goal == 0 ? '' : ' / ${_now.goal}',
              share(_now.won, _now.goal), blue, 'machines', AppPage.analytics),
          leftStat('Approvals', AppPage.approvals),
        ],
    };
  }

  @override
  List<Facts> get facts => switch (role) {
        AppRole.salesManager || AppRole.coordinator || AppRole.staff || AppRole.admin => const [],
        AppRole.finance || AppRole.financeStaff => deals.isEmpty ? const [] : super.facts,
        AppRole.gmSales => [
            if (_now.targets.isNotEmpty)
              Facts('Your team this month', [
                for (final t in _now.targets)
                  Fact(
                      t['employeeName'] as String,
                      (t['visitsTarget'] as num) == 0
                          ? '${t['achievedVisits']}'
                          : '${t['achievedVisits']} / ${t['visitsTarget']}',
                      'visits, ${t['achievedUnits']} of ${t['unitsTarget']} machines sold',
                      part: share(t['achievedVisits'] as num, t['visitsTarget'] as num)
                          .clamp(0, 1)
                          .toDouble()),
              ]),
          ],
        AppRole.hr => [
            if ([
              for (final s in team)
                if (markOn(0, s.key) case final m?
                    when m != DayMark.present && m != DayMark.holiday)
                  Fact(s.name, m.label, '${s.job}, ${s.place}'),
            ] case final away when away.isNotEmpty)
              Facts('Away today', away),
          ],
        AppRole.ceo => [
            if (_now.units.isNotEmpty)
              Facts('Dealerships this month', [
                for (final u in _now.units)
                  Fact(u['name'] as String, '₹${_two(u['wonThisMonthCr'] as num)} Cr',
                      '${u['wonThisMonth']} won, ${u['openLeads']} open worth ₹${_two(u['openCr'] as num)} Cr',
                      part: share(u['wonThisMonth'] as num, u['unitsTarget'] as num)
                          .clamp(0, 1)
                          .toDouble()),
              ], icon: Icons.storefront_rounded),
            if (_now.lateWork.isNotEmpty)
              Facts('Late work', [
                for (final (name, n) in _now.lateWork)
                  Fact(name, '$n late', 'tasks past their time', warn: true),
              ]),
          ],
      };
}

/// One answer from the server for one person.
class _Loaded {
  bool ready = false;
  String name = '', place = '';
  Set<String> may = {};
  int unread = 0;
  double? leaveLeft;
  List<Staff> team = [];
  Map<String, int> prices = {};

  /// Dealerships to choose between. An empty id is all of them.
  List<(String, String)> places = [];

  /// Machine names by id, and the other way round.
  Map<String, String> names = {}, modelIds = {}, kinds = {};
  List<Period> numbers = const [];
  List<Lead> leads = [], lost = [];
  List<Quote> quotes = [];
  List<Deal> deals = [];
  List<TaskItem> tasks = [];
  List<DayEvent> events = [];
  List<WorkItem> work = [];
  Map<String, Map<String, DayMark>> marks = {};
  Set<String> months = {};
  List<_Row> targets = [], units = [];
  List<(String, int)> lateWork = [];
  double wonCr = 0;
  int won = 0, goal = 0;
}

class _Loader {
  _Loader(this.model, Map<String, String> known) {
    to.names = {...known};
  }
  final LiveModel model;
  final to = _Loaded();
  Api get api => model.api;

  static const _yesNo = [
    WorkChoice('Approve', 'Approved'),
    WorkChoice('Do not approve', 'Not approved'),
  ];

  /// Its last answer decides what the person sees, so all of it must arrive.
  Future<_Loaded> run() async {
    final role = model.role, today = SampleModel.today;
    final month = 'year=${today.year}&month=${today.month}';
    final me = await api.get('/auth/me') as _Row;
    final id = me['userId'] as String;
    final units = [
      for (final m in me['memberships'] as List)
        if (m['unitName'] case final String n) n,
    ];
    final everywhere = (me['reach'] as Map?)?['allUnits'] == true;
    to.places = [
      if (everywhere) ('', 'All dealerships'),
      if (everywhere)
        for (final u in rowsOf((await api.get('/org') as _Row)['units'])) ('${u['id']}', '${u['name']}')
      else
        ...{
          for (final m in me['memberships'] as List)
            if (m['unitId'] != null) ('${m['unitId']}', '${m['unitName']}'),
        },
    ];
    to
      ..may = {for (final p in me['permissions'] as List? ?? const []) '$p'}
      ..name = me['name'] as String
      ..place = units.isEmpty ? 'All dealerships' : units.join(', ');
    final sells = role == AppRole.salesManager ||
        role == AppRole.coordinator ||
        role == AppRole.gmSales ||
        role == AppRole.ceo;
    if (sells) await _products();
    await Future.wait([
      _tasks(),
      _meetings(),
      _news(),
      if (role.isMarked) _ownDays(month),
      if (sells) _leads(role),
      if (role == AppRole.salesManager || role == AppRole.gmSales) _targets(month, role, id),
      if (role == AppRole.gmSales || role == AppRole.hr) _visits(role),
      if (role == AppRole.gmSales) _newLeads(),
      if (role == AppRole.salesManager || role == AppRole.gmSales || role == AppRole.ceo)
        _leave('gm'),
      if (role == AppRole.hr) _leave('hr'),
      if (role == AppRole.gmSales || role == AppRole.hr || role == AppRole.ceo)
        _finishedTasks(),
      if (role == AppRole.hr) ...[_team(id), _papers(), _corrections()],
      if (role.isFinance) _payments(),
      if (role == AppRole.ceo) _company(),
    ]);
    return to..ready = true;
  }

  Future<void> _products() async {
    for (final p in await api.get('/sales/products?includeInactive=true') as List) {
      final name = p['name'] as String, id = p['id'] as String;
      to.names[id] = name;
      to.modelIds[name] = id;
      if (p['category'] case final String kind) to.kinds[name] = kind;
      if (p['price']?['standardPrice'] case final num price
          when p['isActive'] == true) {
        to.prices[name] = price.round();
      }
    }
  }

  // ---- Leads and their visits and quotations ----

  Future<void> _leads(AppRole role) async {
    final rows = (await api.get('/sales/leads') as List).cast<_Row>();
    if (role == AppRole.salesManager || role == AppRole.coordinator) {
      await _quotes(rows, role);
    }
    final visits = <String, List<_Row>>{};
    if (role.visits) {
      await Future.wait([
        for (final r in rows)
          api.get('/sales/leads/${r['id']}/visits').then((v) =>
              visits[r['id'] as String] = (v as List).cast<_Row>()),
      ]);
    }
    final orders = <String, String>{};
    if (role.visits) {
      await Future.wait([
        for (final r in rows)
          if (r['paymentRoute'] == 'bank' && r['status'] == 'finance_handoff')
            api.get('/sales/leads/${r['id']}/finance/bank-po').then(
                (po) => orders['${r['id']}'] = '${po['status']}'),
      ]);
    }
    for (final r in rows) {
      if (r['status'] == 'closed_lost') {
        // Its visits are not looked at: nothing on it is waiting any more.
        to.lost.add(_lead(r, const [], role, null)..lost = true);
        continue;
      }
      final lead = _lead(r, visits[r['id']] ?? const [], role, orders['${r['id']}']);
      to.leads.add(lead);
      if (role == AppRole.gmSales &&
          r['paymentRoute'] == 'bank' &&
          r['status'] == 'finance_handoff') {
        await _bankOrder(lead);
      }
    }
    if (role == AppRole.salesManager) {
      model.visitsWaiting = [for (final v in visits.values) ...v]
          .where((v) =>
              v['status'] == 'done' &&
              v['gm_verification_status'] != 'rejected' &&
              v['hr_verification_status'] == 'pending')
          .length;
    }
  }

  LiveLead _lead(_Row r, List<_Row> visits, AppRole role, String? order) {
    final worth = double.tryParse('${r['estimatedValue']}') ?? 0;
    final wants = [
      for (final m in r['machines'] as List)
        QuoteLine(to.names[m['modelId']] ?? 'Machine', (m['quantity'] as num).toInt(),
            (m['expectedPrice'] as num?)?.round()),
    ];
    final status = r['status'] as String;
    final stages = (r['visitStagesCompleted'] as List).length;
    final booked = visits
        .where((v) => v['status'] == 'planned')
        .toList()
      ..sort((a, b) => '${a['scheduled_for']}'.compareTo('${b['scheduled_for']}'));
    final done = visits.where((v) => v['status'] == 'done').toList()
      ..sort((a, b) => '${b['visited_at']}'.compareTo('${a['visited_at']}'));
    final quote = to.quotes
        .where((q) => (q as LiveQuote).leadId == r['id'])
        .firstOrNull as LiveQuote?;
    final (need, next) = _next(r, booked.firstOrNull, done.firstOrNull, quote, role, order);
    final lead = LiveLead(
        id: r['id'] as String,
        gstin: r['gstin'] as String?,
        wants: wants,
        bookedVisit: booked.firstOrNull?['id'] as String?,
        visited: !const {null, 'assigned', 'status_set'}.contains(r['currentStepKey']),
        customer: (r['customerName'] ?? r['title'] ?? 'No name') as String,
        contact: (r['contactPerson'] ?? noContact) as String,
        phone: r['contactNo'] as String?,
        owes: status == 'payment_pursuit',
        owner: r['assignedToName'] as String?,
        ownerId: r['assignedTo'] as String?,
        mapPlace: r['latitude'] == null
            ? '${r['location'] ?? r['town'] ?? ''}'
            : '${r['latitude']},${r['longitude']}',
        place: (r['town'] ?? r['location'] ?? 'No place yet') as String,
        machine: wants.isEmpty ? 'No machine yet' : machineText(wants),
        value: shortRupees(worth * 1e7),
        lakh: (worth * 100).round(),
        step: status == 'closed_won'
            ? LeadStep.won
            : LeadStep.values[stages.clamp(0, LeadStep.finance.index)],
        need: need,
        next: next)
      ..about = r['title'] == r['customerName'] || r['customerName'] == null
          ? '' : textOf(r['title'])
      ..addedBy = textOf(r['createdByName'])
      ..cameFrom = _cameFrom(r);
    for (final v in [...booked, ...done]) {
      to.events.add(DayEvent(_day(v['scheduled_for']), _minutes(v['scheduled_time']),
          'Visit ${lead.customer}', lead.place, lead: lead)
        ..done = v['status'] == 'done'
        ..visit = v['id'] as String?
        ..note = textOf(v['comments'])
        ..report = v['status'] != 'done' ||
                v['gm_verification_status'] != 'pending' ||
                v['hr_verification_status'] != 'pending'
            ? null
            : {
                'id': v['id'], 'personMet': v['person_met'], 'remarks': v['remarks'],
                'nextVisitDate': v['next_visit_date'],
                'machines': [
                  for (final m in rowsOf(v['machine_interests']))
                    if (to.names[m['modelId']] case final name?)
                      {'name': name, 'price': (m['expectedPrice'] as num?)?.round()},
                ],
              }
        ..outcome = v['gm_verification_status'] == 'rejected' ||
                v['hr_verification_status'] == 'rejected'
            ? 'Sent back to you'
            : v['hr_verification_status'] == 'approved'
                ? 'Approved by your GM and HR'
                : v['gm_verification_status'] == 'approved'
                    ? 'Approved by your GM, now with HR'
                    : 'Sent to your GM');
    }
    return lead;
  }

  /// By the same rules as the website's own lists.
  static Set<String> _cameFrom(_Row r) {
    final by = r['createdByRole'];
    final parked = r['createdBy'] != null && r['createdBy'] == r['assignedTo'] &&
        (by == 'gm_sales' || by == 'admin');
    return {
      if (by == 'ceo') Lead.waysIn[0],
      if (r['tenderId'] != null) Lead.waysIn[1],
      if (by == 'sales_manager' || by == 'sales_executive') Lead.waysIn[2],
      if (r['assignedTo'] == null || r['approvalStatus'] == 'pending' || parked) Lead.waysIn[3],
    };
  }

  /// What the person has to do now, worked out from where things stand.
  (LeadNeed, String) _next(
      _Row r, _Row? booked, _Row? done, LiveQuote? quote, AppRole role, String? order) {
    final status = r['status'] as String;
    if (status == 'closed_won') return (LeadNeed.nothing, 'Order won');
    if (status == 'closed_lost') {
      final why = textOf(r['unconvertedReason']);
      return (LeadNeed.nothing, why.isEmpty ? 'Lost' : 'Lost: $why');
    }
    if (r['approvalStatus'] == 'pending') {
      return (LeadNeed.nothing, 'Waiting for the GM to approve this lead');
    }
    if (order == 'none' || order == 'rejected') {
      return (LeadNeed.bankOrder, order == 'none'
          ? 'Add the bank\'s order when it comes'
          : 'The bank\'s order was sent back. Add it again');
    }
    if (status == 'finance_handoff') {
      return (LeadNeed.nothing, r['paymentRoute'] == 'bank'
          ? 'Waiting for the GM to check the bank\'s order'
          : 'Waiting for Finance to confirm the advance');
    }
    if (status == 'payment_pursuit') {
      final due = r['paymentDueDate'];
      return (LeadNeed.nothing,
          due == null ? 'Money is still due' : 'Rest of the money is due ${shortDate(_day(due))}');
    }
    if (!role.visits) {
      final n = r['visitCount'] as num;
      return (LeadNeed.nothing, '${r['assignedToName']}, ${n == 1 ? '1 visit' : '$n visits'}');
    }
    if (booked != null) {
      final day = _day(booked['scheduled_for']), time = booked['scheduled_time'];
      final when = time == null ? '' : ' at ${'$time'.toLowerCase()}';
      if (!day.isAfter(SampleModel.today)) {
        return (LeadNeed.logVisit, DateUtils.isSameDay(day, SampleModel.today)
            ? 'Visit today$when'
            : 'Visit was booked for ${shortDate(day)}');
      }
      return (LeadNeed.nothing, 'Visit booked for ${shortDate(day)}$when');
    }
    if (done == null) return (LeadNeed.bookVisit, 'Needs a visit booked');
    if (done['gm_verification_status'] == 'rejected' ||
        done['hr_verification_status'] == 'rejected') {
      final why = '${done['gm_note'] ?? done['hr_note'] ?? 'please do it again'}';
      return (LeadNeed.redoVisit, 'Sent back: ${why.toLowerCase()}');
    }
    return switch (quote?.status) {
      null => (LeadNeed.askQuotation, done['gm_verification_status'] == 'pending'
          ? 'The GM is checking your visit. Quotation is next'
          : 'Visit approved. Quotation is next'),
      QuoteStatus.asked => (LeadNeed.nothing, 'Quotation is being prepared'),
      QuoteStatus.ready => (LeadNeed.shareQuotation, 'Quotation is ready to share'),
      QuoteStatus.shared => quote!.isFinal
          ? (LeadNeed.handOver, 'Final price agreed. Hand it to Finance')
          : (LeadNeed.finalPrice, 'Quotation shared. Agree on the final price'),
    };
  }

  Future<void> _quotes(List<_Row> leads, AppRole role) async {
    final queue = (await api.get('/sales/quotations-queue') as List).cast<_Row>();
    final own = {for (final l in leads) l['id']: l};
    // Only the newest version of each lead's quotation counts.
    final newest = <String, _Row>{};
    for (final q in queue) {
      final old = newest[q['leadId']];
      if (old == null || (q['version'] as num) > (old['version'] as num)) {
        newest[q['leadId'] as String] = q;
      }
    }
    final full = await Future.wait([
      for (final q in newest.values) api.get('/sales/quotations/${q['id']}'),
    ]);
    for (final (i, row) in newest.values.indexed) {
      final q = full[i] as _Row;
      final asked = DateTime.parse(q['requestedAt'] as String)
          .toUtc()
          .add(const Duration(hours: 5, minutes: 30));
      final days = SampleModel.today.difference(DateUtils.dateOnly(asked)).inDays;
      final quote = LiveQuote(
          id: q['id'] as String,
          leadId: q['leadId'] as String,
          isFinal: q['isFinal'] == true,
          customer: row['customerName'] as String,
          askedBy: q['requestedByName'] as String,
          asked: switch (days) { <= 0 => 'today', 1 => 'yesterday', _ => '$days days ago' },
          late: days > 1 && q['status'] == 'requested',
          site: (q['deliverySite'] ?? own[q['leadId']]?['town'] ?? '') as String,
          gstin: (q['customerGstin'] ?? own[q['leadId']]?['gstin'] ?? '') as String,
          pan: (q['customerPan'] ?? '') as String,
          note: (q['note'] ?? '') as String,
          status: switch (q['status']) {
            'requested' => QuoteStatus.asked,
            'drafted' => QuoteStatus.ready,
            _ => QuoteStatus.shared,
          },
          lines: [
            for (final l in q['items'] as List)
              QuoteLine((l['modelName'] ?? to.names[l['modelId']] ?? 'Machine') as String,
                  (l['quantity'] as num).toInt(), (l['basicPrice'] as num?)?.round()),
          ])
        ..gst = (q['gstPercent'] as num? ?? 18).toDouble()
        ..gstChosen = q['gstPercent'] != null
        ..tcs = (q['tcsPercent'] as num? ?? 1).toDouble()
        ..rto = (q['registrationRto'] ?? '') as String
        ..extras = (q['focItems'] ?? '') as String
        ..registeredByUs = q['registeredBy'] != 'Customer'
        ..insurance = q['insuranceIncluded'] == true
            ? null
            : (q['insuranceAmount'] as num?)?.round();
      to.quotes.add(quote);
      if (role == AppRole.coordinator && quote.status == QuoteStatus.asked) {
        to.work.add(WorkItem(AppPage.quotations, 'To prepare', quote.customer,
            '${quote.machines}, asked ${quote.asked}', 'Prepare', const [],
            late: quote.late, job: quote));
      }
    }
  }

  Future<void> _targets(String month, AppRole role, String id) async {
    to.targets = [
      for (final t in (await api.get('/sales/monthly-targets?$month') as List).cast<_Row>())
        if (role == AppRole.gmSales || t['employeeId'] == id) t,
    ];
  }

  // ---- Approvals ----

  Future<void> _visits(AppRole role) async {
    final who = role == AppRole.hr ? 'hr' : 'gm';
    for (final v in await api.get('/sales/visits/verification/$who') as List) {
      final at = _when(v['visitedAt']);
      final place = '${v['placeName'] ?? 'Place not known'}';
      final far = RegExp(r'Logged (\d+) m').firstMatch('${v['flagReason']}');
      final away = far == null ? 0 : int.parse(far[1]!);
      to.work.add(WorkItem(
          AppPage.approvals, 'Visits', '${v['customerName'] ?? v['leadTitle']}',
          'Visited by ${v['employeeName']}${who == 'hr' ? ', verified by the GM' : ''}',
          'Check', const [],
          facts: [
            ('Met', '${v['personMet'] ?? 'Not written'}'),
            ('Place', place),
            ('Time', at),
            if (v['unitName'] case final String u) ('Dealership', u),
          ],
          job: VisitProof(
              by: v['employeeName'] as String,
              stamp: '${place.split(',').first}, $at',
              remark: v['remarks'] as String?,
              photoKey: v['photoObjectKey'] as String?,
              flag: v['flagged'] != true
                  ? null
                  : far == null
                      ? '${v['flagReason']}. Look closely.'
                      : 'This was logged ${away < 1000 ? '$away m' : '${(away / 1000).round()} km'} '
                          'away from the customer. Look closely.'),
          send: (yes, reason) => api.post('/sales/visits/${v['visitId']}/verify/$who',
              {'approve': yes, 'note': reason.isEmpty ? null : reason})));
    }
  }

  Future<void> _newLeads() async {
    for (final l in await api.get('/sales/leads/pending-approval') as List) {
      to.work.add(WorkItem(AppPage.approvals, 'New leads',
          '${l['customerName'] ?? l['title']}', 'Added by ${l['createdByName'] ?? l['assignedToName']}',
          'Open', _yesNo,
          facts: [
            ('Contact', '${l['contactPerson'] ?? 'Not written'}'),
            ('Place', '${l['town'] ?? l['location'] ?? 'Not written'}'),
            ('Value', shortRupees((double.tryParse('${l['estimatedValue']}') ?? 0) * 1e7)),
          ],
          whyNot: const ['Somebody else has this customer', 'Not a real enquiry', 'Details are missing'],
          send: (yes, reason) => api.post('/sales/leads/${l['id']}/approval', {
                'approve': yes,
                'rejectionReason': yes ? null : reason,
              })));
    }
  }

  Future<void> _bankOrder(LiveLead lead) async {
    final po = await api.get('/sales/leads/${lead.id}/finance/bank-po') as _Row;
    if (po['status'] != 'waiting') return;
    to.work.add(WorkItem(AppPage.approvals, 'Bank orders', lead.customer,
        '${lead.value}, added by ${po['uploadedByName']}', 'Open', _yesNo,
        facts: [('Machine', lead.machine), ('Value', lead.value),
          ('Added by', '${po['uploadedByName']}')],
        whyNot: const ['Not clear', 'Wrong amount', 'Wrong customer'],
        paper: () => _openFile('bank\'s order',
            () => api.post('/media/presign-download', {'objectKey': po['objectKey']})),
        send: (yes, reason) => api.post(
            '/sales/leads/${lead.id}/finance/bank-po/verify',
            {'approve': yes, 'note': reason.isEmpty ? null : reason})));
  }

  Future<void> _leave(String queue) async {
    for (final l in await api.get('/hr/leave-requests?queue=$queue') as List) {
      final from = _day(l['startDate']), until = _day(l['endDate']);
      final n = until.difference(from).inDays + 1;
      final kind = leaveNames[l['leaveType']] ?? 'Leave';
      final left = l['availableLeaveBalance'] as num?;
      to.work.add(WorkItem(AppPage.approvals, 'Leave', l['employeeName'] as String,
          '$kind, ${n == 1 ? '1 day' : '$n days'}', 'Open', _yesNo,
          facts: [
            ('Role', roleName('${l['role']}')),
            ('From', shortDate(from)),
            ('For', n == 1 ? '1 day' : '$n days'),
            ('Why', '${l['reason']}'),
            if (left != null) ('Leave left', '$left'),
            if (l['hasScheduledVisitConflict'] == true)
              ('Careful', '${l['conflictingVisitsCount']} visits are booked then'),
          ],
          whyNot: const ['Too many people are away', 'Important work on that day', 'Not enough leave left'],
          send: (yes, reason) => api.post('/hr/leave-requests/${l['id']}/$queue-approval',
              {'approve': yes, 'note': reason.isEmpty ? null : reason})));
    }
  }

  /// Work this person gave to others, now finished and waiting for them.
  Future<void> _finishedTasks() async {
    final found = await api.get('/tasks?view=assigned_by_me&status=in_review&limit=50');
    for (final t in found['rows'] as List) {
      to.work.add(WorkItem(AppPage.approvals, 'Finished tasks', TaskWords.read(t['title']).title,
          'Done by ${t['assigneeName']}', 'Open', const [
        WorkChoice('Yes, it is done', 'Closed'),
        WorkChoice('Not done yet', 'Sent back'),
      ],
          icon: Icons.task_alt_rounded,
          facts: [('Done by', '${t['assigneeName']}')],
          send: (yes, _) => api.patch('/tasks/${t['id']}/status', {
                'status': yes ? 'closed' : 'in_progress',
                'confirmComplete': yes ? true : null,
              })));
    }
  }

  // ---- HR ----

  /// Everybody but yourself: nobody may mark their own attendance.
  Future<void> _team(String me) async {
    to.team = [
      for (final e in await api.get('/hr/admin/employees') as List)
        if (e['id'] != me)
          Staff(e['name'] as String, roleName('${e['role_code']}'),
            (e['unit_name'] ?? 'Head office') as String, e['id'] as String),
    ]..sort((a, b) => '${a.place} ${a.name}'.compareTo('${b.place} ${b.name}'));
    await model._loadMonth(to, SampleModel.today);
  }

  /// Days somebody forgot to apply for.
  Future<void> _corrections() async {
    for (final r in rowsOf(await api.get('/hr/regularisation-requests?queue=hr'))) {
      if (r['status'] != 'pending') continue;
      final days = [for (final d in r['days'] as List) shortDate(_day(d))].join('; ');
      final kind = leaveNames[r['leaveTypeCode']] ?? 'Leave';
      to.work.add(WorkItem(AppPage.approvals, 'Attendance to correct',
          r['employeeName'] as String, '$kind for $days', 'Open', _yesNo,
          facts: [('Role', roleName('${r['role']}')), ('Days', days), ('Change to', kind),
            ('Why', '${r['reason']}')],
          whyNot: const ['Not enough leave left', 'They were at work', 'Asked too late'],
          send: (yes, reason) => api.post('/hr/regularisation-requests/${r['id']}/decision',
              {'approve': yes, 'note': reason.isEmpty ? null : reason})));
    }
  }

  static const _paperNames = {
    'photo': 'Photo', 'marksheet': 'Marksheet', 'aadhaar': 'Aadhaar', 'pan': 'PAN',
  };

  Future<void> _papers() async {
    final people = <String, List<_Row>>{};
    for (final d in await api.get('/hr/onboarding/documents?queue=hr') as List) {
      (people[d['employeeId'] as String] ??= []).add(d as _Row);
    }
    for (final docs in people.values) {
      final papers = LivePapers(
          '${docs.first['employeeName']}',
          [roleName('${docs.first['employeeRole']}'), ?docs.first['employeeUnit'] as String?]
              .join(', '),
          {
            for (final d in docs)
              _paperNames[d['docType']] ?? '${d['docType']}': d['id'] as String,
          });
      to.work.add(WorkItem(AppPage.approvals, 'Joining papers', papers.person,
          docs.length == 1 ? '1 paper to check' : '${docs.length} papers to check',
          'Check', const [],
          job: papers,
          send: (_, _) async {
            for (final e in papers.ids.entries) {
              final why = papers.said[e.key]!;
              await api.post('/hr/onboarding/documents/${e.value}/decision',
                  {'approve': why.isEmpty, 'reason': why.isEmpty ? null : why});
            }
          }));
    }
  }

  // ---- Finance ----

  Future<void> _payments() async {
    final rows = (await api.get('/sales/finance/queue') as List).cast<_Row>();
    final more = await Future.wait([
      for (final r in rows) api.get('/sales/leads/${r['id']}/finance/due'),
    ]);
    for (final (i, r) in rows.indexed) {
      final due = more[i] as _Row;
      final price = (due['quotedTotal'] as num?)?.round() ?? 0;
      final received = (due['receivedTotal'] as num).round();
      final bank = r['payment_route'] == 'bank';
      final step = r['status'] == 'payment_pursuit'
          ? DealStep.due
          : bank
              ? DealStep.bank
              : r['payment_route'] == 'advance' ? DealStep.advance : DealStep.sign;
      final until = r['payment_due_date'] == null ? null : _day(r['payment_due_date']);
      final late = until != null && until.isBefore(SampleModel.today);
      final expected = step == DealStep.advance
          ? (double.tryParse('${r['expected_advance_amount']}') ?? 0).round()
          : price - received;
      final deal = LiveDeal(
          id: r['id'] as String,
          customer: r['customer_name'] as String,
          // Finance may not open the lead, so its title is all there is.
          machine: (r['title'] ?? r['customer_name']) as String,
          dealership: (r['dealership'] ?? 'Head office') as String,
          by: r['sales_employee_name'] as String,
          price: price,
          received: received,
          expected: expected,
          step: step,
          dueText: until == null
              ? 'No date was promised'
              : late
                  ? 'Late. It was due ${shortDate(until)}'
                  : 'It is due ${shortDate(until)}');
      to.deals.add(deal);
      if (step == DealStep.bank) continue;
      to.work.add(WorkItem(
          AppPage.payments, '', deal.customer,
          switch (step) {
            DealStep.advance => 'Confirm the ${shortRupees(expected)} advance',
            DealStep.due => '${shortRupees(deal.left)}, '
                '${until == null ? 'no date' : '${late ? 'was due' : 'due'} ${shortDate(until)}'}',
            _ => 'Check it is ready to sign',
          },
          step == DealStep.due ? 'Record' : 'Check', const [],
          late: late, job: deal, send: (yes, reason) => _money(deal, yes, reason)));
    }
  }

  Future<void> _money(LiveDeal d, bool yes, String reason) async {
    final at = '/sales/leads/${d.id}/finance';
    final note = reason.isEmpty ? null : reason;
    final money = {'amount': d.arrived, 'bankReferenceNumber': d.reference, 'note': note};
    switch (d.step) {
      case DealStep.advance when yes:
        await api.post('$at/confirm-advance', money);
      case DealStep.due when yes:
        final all = d.arrived >= d.left;
        final now = await api.post('$at/payments',
            {...money, 'kind': all ? 'final' : 'instalment'}) as _Row;
        // Paid in full closes the order.
        if (now['isSettled'] == true) {
          await api.post('$at/verify-payment', {'approve': true});
        }
      case DealStep.due:
        await api.post('$at/payment-not-received', {'note': reason});
      default:
        await api.post('$at/ready-to-sign',
            {'approve': yes, 'note': note});
    }
  }

  // ---- The CEO's numbers ----

  Future<void> _company() async {
    final [all, month, people] = await Future.wait([
      api.get('/analytics/dashboard'),
      api.get('/sales/company-overview'),
      api.get('/tasks/team'),
    ]);
    int n(Object? v) => (v as num).toInt();
    double sum(Iterable<dynamic> rows, String key) =>
        rows.fold(0, (s, r) => s + (r[key] as num));
    to.units = (month['units'] as List).cast<_Row>();
    to
      ..won = sum(to.units, 'wonThisMonth').round()
      ..wonCr = sum(to.units, 'wonThisMonthCr')
      ..goal = sum(to.units, 'unitsTarget').round()
      ..lateWork = [
        for (final p in people as List)
          if (n(p['overdueCount']) > 0) (p['name'] as String, n(p['overdueCount'])),
      ];
    final places = all['byDealership'] as List, totals = all['totals'] as _Row;
    to.numbers = [
      Period(
          'So far',
          (all['conversion']['overallRatePct'] as num).round(),
          n(totals['openLeads']),
          sum(places, 'wonValue'),
          n(all['visitStats']['visitsDone']),
          [for (final s in all['funnel'] as List) n(s['leadsReached'])],
          [for (final t in const ['hot', 'warm', 'cold']) n(all['temperature'][t])],
          [
            for (final p in places)
              (p['unitName'] as String, (p['wonValue'] as num).toDouble(),
                  n(p['closedWon']), n(p['openLeads']),
                  double.parse((p['pipelineValue'] as num).toStringAsFixed(2))),
          ],
          [
            for (final e in all['byEmployee'] as List)
              (e['employeeName'] as String, n(e['closedWon']), n(e['totalLeads']),
                  n(e['visits'])),
          ],
          [for (final s in all['funnel'] as List) s['label'] as String]),
    ];
  }

  // ---- Everyone ----

  Future<void> _tasks() async {
    final found = await api.get('/tasks?view=assigned_to_me&limit=100');
    final today = SampleModel.today;
    for (final t in found['rows'] as List) {
      final status = t['status'] as String;
      final done = status == 'closed' || status == 'in_review';
      if (status == 'cancelled') continue;
      // Finished work stays for the day it was finished.
      if (done && !DateUtils.isSameDay(_local(t['updatedAt']), today)) continue;
      final day = t['deadlineDate'] == null ? null : _day(t['deadlineDate']);
      final minutes = _minutes(t['deadlineTime']);
      final time = minutes < 0 ? '' : ', ${clock(minutes ~/ 60, minutes % 60)}';
      final isToday = day != null && DateUtils.isSameDay(day, today);
      final late = t['isOverdue'] == true;
      to.tasks.add(LiveTask(
          t['id'] as String, status, (t['allowedTransitions'] as List).contains('closed'),
          t['title'] as String,
          t['isSelfAssigned'] == true ? 'Added by you' : 'From ${t['assignerName']}',
          day == null
              ? 'No date'
              : '${late ? 'Was due ' : ''}${isToday ? late ? 'today' : 'Today' : shortDate(day)}$time',
          late ? TaskGroup.late : isToday ? TaskGroup.today : TaskGroup.later,
          minutes < 0 ? null : minutes)
        ..done = done
        ..customer = TaskWords.read('', t['description']).customer);
    }
  }

  Future<void> _news() async {
    final news = await api.get('/notifications?unread=true');
    to.unread = news is Map ? (news['unreadCount'] as num).toInt() : 0;
  }

  Future<void> _meetings() async {
    for (final m in await api.get('/meetings') as List) {
      if (m['date'] == null || m['status'] == 'CANCELLED') continue;
      to.events.add(DayEvent(_day(m['date']), _minutes(m['time']), m['title'] as String,
          '${m['location'] ?? m['agenda'] ?? 'Meeting'}', meeting: m as _Row));
    }
  }

  /// Your own marks, leave left and the last leave you asked for.
  Future<void> _ownDays(String month) async {
    final [days, left, asked] = await Future.wait([
      api.get('/hr/attendance?$month'),
      api.get('/hr/leave-balance'),
      api.get('/hr/leave-requests?queue=mine'),
    ]);
    to.marks[''] = _marksIn(days as List);
    to.leaveLeft = (left as List).isEmpty
        ? null
        : left.fold<double>(0, (s, b) => s + (b['balance'] as num));
    final rows = (asked as List).cast<_Row>()
      ..sort((a, b) => '${b['createdAt']}'.compareTo('${a['createdAt']}'));
    final last = rows
        .where((l) => !_day(l['endDate']).isBefore(SampleModel.today))
        .firstOrNull;
    if (last == null) {
      model.leaveAsked.remove(model.role);
      return;
    }
    final what = '${leaveNames[last['leaveType']] ?? 'Leave'} from '
        '${shortDate(_day(last['startDate']))}';
    final gm = last['gmApprovalStatus'], hr = last['hrApprovalStatus'];
    model.leaveAsked[model.role] = gm == 'rejected' || hr == 'rejected'
        ? '$what was not approved'
        : hr == 'approved'
            ? '$what is approved'
            : gm == 'approved' ? '$what, now with HR' : '$what, waiting for your manager';
  }
}

// ---- The server's records behind the app's shapes ----

class LiveLead extends Lead {
  LiveLead({
    required this.id,
    required this.gstin,
    required this.wants,
    required this.bookedVisit,
    required this.visited,
    required super.customer,
    required super.contact,
    required super.place,
    required super.machine,
    required super.value,
    required super.lakh,
    required super.step,
    required super.need,
    required super.next,
    required super.phone,
    required this.owner,
    required this.ownerId,
    required this.owes,
    required this.mapPlace,
  });
  @override
  final String id, mapPlace;
  @override
  final String? owner, ownerId;
  @override
  final bool owes;
  @override
  final String? bookedVisit;

  /// Somebody has been there before.
  final bool visited;
  @override
  final String? gstin;
  @override
  final List<QuoteLine> wants;
}

class LiveQuote extends Quote {
  LiveQuote({
    required this.id,
    required this.leadId,
    required this.isFinal,
    required super.customer,
    required super.askedBy,
    required super.asked,
    required super.lines,
    required super.site,
    required super.gstin,
    required super.pan,
    required super.late,
    required super.note,
    required super.status,
  });
  final String id, leadId;
  final bool isFinal;
}

class LiveDeal extends Deal {
  LiveDeal({
    required this.id,
    required super.customer,
    required super.machine,
    required super.dealership,
    required super.by,
    required super.price,
    required super.step,
    required super.received,
    required super.expected,
    required super.dueText,
  });
  final String id;
}

class LiveTask extends TaskItem {
  LiveTask(String id, this.status, this.canClose, String written, String from, String due,
      TaskGroup group, int? minutes) : super(written, from, due, group, minutes, id);
  @override
  final String status;
  final bool canClose;
}

class LivePapers extends JoiningPapers {
  LivePapers(String person, String job, this.ids)
      : super(person, job, ids.keys.toList());
  final Map<String, String> ids;
}

// ---- Codes and dates ----

const _markCodes = {
  DayMark.present: 'PP', DayMark.holiday: 'HLD', DayMark.casual: 'CL',
  DayMark.sick: 'SL', DayMark.earned: 'EL', DayMark.compOff: 'CO',
  DayMark.unpaid: 'LWP',
};

Map<String, DayMark> _marksIn(List<dynamic> days) => {
      for (final d in days)
        for (final m in _markCodes.entries)
          if (m.value == d['absenceCode']) _iso(_day(d['workDate'])): m.key,
    };

String _two(num v) => v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
String _month(DateTime d) => '${d.year}-${d.month}';
const _iso = isoDay, _day = dayOf, _local = inIndia;

/// "Today, 3:40 pm" or "Tue, 29 Dec, 3:40 pm".
String _when(Object? v) {
  if (v == null) return 'Time not known';
  final d = _local(v), time = clock(d.hour, d.minute);
  final ago = SampleModel.today
      .difference(DateTime(d.year, d.month, d.day))
      .inDays;
  return '${ago == 0 ? 'Today' : ago == 1 ? 'Yesterday' : shortDate(d)}, $time';
}

/// Minutes after midnight in "4:30 PM", or -1.
int _minutes(Object? v) {
  final m = RegExp(r'(\d{1,2})(?::(\d\d))?\s*(am|pm)?', caseSensitive: false)
      .firstMatch('${v ?? ''}');
  if (m == null) return -1;
  final hour = int.parse(m[1]!), half = m[3]?.toLowerCase();
  return (half == null ? hour : hour % 12 + (half == 'pm' ? 12 : 0)) * 60 +
      int.parse(m[2] ?? '0');
}

Future<String?> _openFile(String name, Future<Object?> Function() ask) async {
  try {
    final link = await ask() as Map;
    final opened = await launchUrl(
        Uri.parse((link['downloadUrl'] ?? link['url']) as String),
        mode: LaunchMode.externalApplication);
    return opened ? null : 'This phone could not open the $name.';
  } on ApiProblem catch (e) {
    return e.text;
  }
}
