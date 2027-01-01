import 'package:flutter/material.dart';

import '../blobs.dart';
import '../compact.dart';
import '../components.dart';
import '../job_widgets.dart';
import '../jobs.dart';
import '../sample_data.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import '../work.dart';
import 'help_page.dart';

/// The Coordinator's desk: what to prepare, what is ready, what went out.
class QuotationsTab extends StatefulWidget {
  const QuotationsTab({super.key});
  @override
  State<QuotationsTab> createState() => _QuotationsTabState();
}

class _QuotationsTabState extends State<QuotationsTab> {
  QuoteStatus _show = QuoteStatus.asked;

  @override
  Widget build(BuildContext context) {
    final model = SampleScope.of(context);
    List<Quote> by(QuoteStatus s) =>
        model.quotes.where((q) => q.status == s).toList();
    final list = by(_show);
    final waiting = by(QuoteStatus.asked).length;
    return CompactPage(
      title: 'Quotations',
      subtitle: waiting == 0 ? 'Nothing to prepare' : '$waiting to prepare',
      onHelp: () => openHelp(context),
      children: [
        Segments([for (final s in QuoteStatus.values) (s.label, by(s).length)],
            index: _show.index,
            onTap: (i) => setState(() => _show = QuoteStatus.values[i])),
        const SizedBox(height: 12),
        if (_show != QuoteStatus.asked && list.isNotEmpty) ...[
          HeroCard(_show == QuoteStatus.ready ? 'Ready to share' : 'Shared with customers',
              shortRupees(list.fold(0, (s, q) => s + q.total)),
              icon: Icons.request_quote_outlined,
              note: '${list.length} ${list.length == 1 ? 'quotation' : 'quotations'}'),
          const SizedBox(height: 10),
        ],
        if (list.isEmpty)
          const RowGroup(children: [
            CompactRow(
                leading: IconTile(Icons.check_rounded, tone: Tone.green, size: 40),
                title: 'Nothing here now',
                text: 'New ones will show up here'),
          ])
        else
          RowGroup(indent: 66, children: [
            for (final q in list)
              if (_show == QuoteStatus.asked)
                WorkRow(model.itemFor(q))
              else
                CompactRow(
                  leading: Monogram(q.customer, size: 40),
                  title: q.customer,
                  text: _show == QuoteStatus.ready
                      ? '${shortRupees(q.total)}, waiting for ${q.askedBy.split(' ').first} to share'
                      : '${shortRupees(q.total)}, shared by ${q.askedBy.split(' ').first}',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => QuoteViewPage(q))),
                  trailing: const Icon(Icons.chevron_right_rounded,
                      color: AppColors.inkMuted)),
          ]),
      ],
    );
  }
}

/// A finished quotation, to read.
class QuoteViewPage extends StatelessWidget {
  const QuoteViewPage(this.quote, {super.key});
  final Quote quote;
  @override
  Widget build(BuildContext context) => JobPage(
        title: quote.customer,
        note: quote.status.label,
        actions: const [],
        children: [
          _Totals(quote),
          const SizedBox(height: 12),
          RowGroup(children: [
            for (final (name, value) in [
              ('Asked by', quote.askedBy),
              ('Machines', quote.machines),
              ('Deliver to', quote.site),
              ('GST number', quote.gstin),
              ('PAN', quote.pan),
            ])
              Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                  child: SumRow(name, value)),
          ]),
        ],
      );
}

class _Totals extends StatelessWidget {
  const _Totals(this.q);
  final Quote q;
  @override
  Widget build(BuildContext context) {
    return HeroCard('Total', rupees(q.total),
        icon: Icons.request_quote_outlined,
        note: q.insurance == null
            ? 'Insurance is in the price'
            : 'Insurance is paid on top: ${rupees(q.insurance!)}',
        facts: [
          (rupees(q.subtotal), 'machines'),
          (rupees(q.gstAmount), 'GST ${percent(q.gst)}%'),
          (rupees(q.tcsAmount), 'TCS ${percent(q.tcs)}%'),
        ]);
  }
}

String percent(num v) => v == v.roundToDouble() ? '${v.round()}' : '$v';

/// The same form asks for a quotation and prepares one, as on the website.
/// It starts filled in, so most people only check it.
class QuotePage extends StatefulWidget {
  const QuotePage.ask(this.quote, {super.key, required this.lead})
      : item = null;
  const QuotePage.prepare(this.quote, {super.key, required this.item})
      : lead = null;
  final Quote quote;
  final Lead? lead;
  final WorkItem? item;
  @override
  State<QuotePage> createState() => _QuotePageState();
}

enum _Part { tax, delivery, customer }

class _QuotePageState extends State<QuotePage> {
  static final _gstinShape = RegExp(r'^\d{2}[A-Z]{5}\d{4}[A-Z][1-9A-Z]Z[\dA-Z]$');
  static final _panShape = RegExp(r'^[A-Z]{5}\d{4}[A-Z]$');

  late final Quote q = widget.quote;
  bool get _asking => widget.lead != null;

  TextEditingController _c(String text) => TextEditingController(text: text);
  late final _gst = _c(percent(q.gst)), _tcs = _c(percent(q.tcs)),
      _insurance = _c(''), _site = _c(q.site), _rto = _c(q.rto),
      _extras = _c(q.extras), _gstin = _c(q.gstin), _pan = _c(q.pan),
      _note = _c(q.note);
  late final Map<QuoteLine, TextEditingController> _prices = {
    for (final l in q.lines) l: _priceBox(l),
  };
  final _scroll = ScrollController();
  final Set<_Part> _open = {};
  bool _insuranceExtra = false, _tried = false;
  PdfFile? _pdf;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _usual());
  }

  /// Fills in the company's own GST rate and insurance, unless somebody typed.
  Future<void> _usual() async {
    if (!mounted || q.lines.isEmpty) return;
    final before = _gst.text;
    try {
      final now = await SampleScope.of(context).usualPrices(q.lines.first.model);
      if (!mounted) return;
      if (now.gst case final rate? when !q.gstChosen && _gst.text == before) {
        _gst.text = percent(rate);
        setState(() => q.gst = rate.toDouble());
      }
      if (now.insurance case final cost? when _insurance.text.isEmpty) {
        _insurance.text = groupDigits('$cost');
      }
    } on ApiProblem {
      // Then the person writes the rate.
    }
  }

  TextEditingController _priceBox(QuoteLine l) =>
      _c(l.price == null ? '' : groupDigits('${l.price}'));

  @override
  void dispose() {
    for (final c in [_gst, _tcs, _insurance, _site, _rto, _extras, _gstin, _pan,
        _note, ..._prices.values]) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  void _read() => setState(() {
        q
          ..gst = double.tryParse(_gst.text) ?? 0
          ..tcs = double.tryParse(_tcs.text) ?? 0
          ..insurance = _insuranceExtra ? moneyIn(_insurance) ?? 0 : null
          ..site = _site.text.trim()
          ..rto = _rto.text.trim()
          ..extras = _extras.text.trim()
          ..gstin = _gstin.text.trim()
          ..pan = _pan.text.trim()
          ..note = _note.text.trim();
        for (final l in q.lines) {
          l.price = moneyIn(_prices[l]!);
        }
      });

  bool get _pricesMissing => q.lines.any((l) => (l.price ?? 0) == 0);
  String? get _gstError =>
      double.tryParse(_gst.text) == null ? 'Enter the GST rate' : null;
  String? get _insuranceError => _insuranceExtra && (q.insurance ?? 0) == 0
      ? 'Enter the insurance amount'
      : null;
  String? get _gstinError => q.gstin.isEmpty
      ? 'GST number is missing'
      : _gstinShape.hasMatch(q.gstin) ? null : 'A GST number has 15 characters';
  String? get _panError => q.pan.isEmpty
      ? 'PAN is missing'
      : _panShape.hasMatch(q.pan) ? null : 'A PAN looks like ABCDE1234F';

  /// The first thing that stops it from being sent.
  String? get _wrong => _pricesMissing
      ? 'Enter the price of every machine'
      : _gstError ?? _insuranceError ?? _gstinError ?? _panError ??
          (!_asking && _pdf == null ? 'Add the quotation PDF' : null);

  Future<void> _done() async {
    if (_wrong != null) {
      setState(() {
        _tried = true;
        if ((_gstError ?? _insuranceError) != null) _open.add(_Part.tax);
        if ((_gstinError ?? _panError) != null) _open.add(_Part.customer);
      });
      if (_pricesMissing) {
        _scroll.animateTo(0,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
      return;
    }
    final model = SampleScope.of(context), page = Navigator.of(context);
    final ok = await saved(
        context,
        _asking
            ? model.quotationAsked(widget.lead!, q)
            : model.quotationReady(widget.item!, q, _pdf!));
    if (!ok || !mounted) return;
    page.pop();
    showNote(
        page.context,
        _asking
            ? 'Asked for a quotation for ${q.customer}'
            : '${q.askedBy} can now share it with ${q.customer}');
  }

  Future<void> _addMachine() async {
    final prices = SampleScope.of(context).prices;
    final model = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Which machine?', style: AppText.pageTitle)),
          for (final m in prices.entries)
            CompactRow(
                leading: const IconTile(Icons.agriculture_rounded, size: 40),
                title: m.key,
                text: '${shortRupees(m.value)} on the price list',
                onTap: () => Navigator.of(sheet).pop(m.key)),
        ]),
      ),
    );
    if (model == null || !mounted) return;
    setState(() {
      final line = QuoteLine(model, 1, prices[model]);
      q.lines.add(line);
      _prices[line] = _priceBox(line);
    });
  }

  @override
  Widget build(BuildContext context) => JobPage(
        title: _asking ? 'Ask for a quotation' : 'Prepare the quotation',
        scroll: _scroll,
        actions: [
          if (_tried && _wrong != null)
            Text(_wrong!,
                textAlign: TextAlign.center,
                style: AppText.row.copyWith(color: AppColors.red)),
          PrimaryButton(_asking ? 'Send to the quotation desk' : 'Save quotation',
              icon: _asking ? Icons.send_rounded : Icons.check_rounded,
              onPressed: _done),
        ],
        children: [
          Row(children: [
            Monogram(q.customer, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(q.customer, style: AppText.section),
                Text(
                    _asking
                        ? 'Filled in for you. Check it, then send.'
                        : 'Asked by ${q.askedBy}, ${q.asked}',
                    style: AppText.meta),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          if (!_asking && q.note.isNotEmpty)
            Notice(Icons.chat_bubble_outline_rounded, q.note, tone: Tone.blue),
          const GroupTitle('Machines'),
          RowGroup(children: [
            for (final l in q.lines) _machine(l),
            InkWell(
              onTap: _addMachine,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  const Icon(Icons.add_rounded, size: 22, color: AppColors.blue),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text('Add another machine',
                          style: AppText.row.copyWith(color: AppColors.blue))),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          _Totals(q),
          const GroupTitle('Other details'),
          RowGroup(children: [
            _part(_Part.tax, Icons.percent_rounded, 'Tax and insurance',
                'GST ${_gst.text}%, TCS ${_tcs.text}%, insurance ${_insuranceExtra ? 'extra' : 'included'}',
                _gstError ?? _insuranceError, [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                    child: LabelField('GST %', _gst,
                        number: true, onChanged: _read, error: _tried ? _gstError : null)),
                const SizedBox(width: 12),
                Expanded(
                    child: LabelField('TCS %', _tcs, number: true, onChanged: _read)),
              ]),
              _choice('Insurance', 'In the price', 'Extra', !_insuranceExtra, (v) {
                _insuranceExtra = !v;
                _read();
              }),
              if (_insuranceExtra)
                LabelField('Insurance amount', _insurance,
                    money: true,
                    onChanged: _read,
                    error: _tried ? _insuranceError : null),
            ]),
            _part(_Part.delivery, Icons.local_shipping_outlined,
                'Delivery and registration',
                '${q.site}, registered by ${q.registeredByUs ? 'Hiralal' : 'the customer'}',
                null, [
              LabelField('Deliver to', _site, onChanged: _read),
              _choice('Who registers it?', 'Hiralal', 'Customer', q.registeredByUs,
                  (v) => setState(() => q.registeredByUs = v)),
              LabelField('RTO office', _rto,
                  help: 'The town where it is registered', onChanged: _read),
              LabelField('Free items', _extras,
                  hint: 'Example: a tool kit', onChanged: _read),
            ]),
            _part(_Part.customer, Icons.badge_outlined, 'Customer\'s GST and PAN',
                '${q.gstin}, ${q.pan}', _gstinError ?? _panError, [
              LabelField('GST number', _gstin,
                  capitals: true, onChanged: _read, error: _tried ? _gstinError : null),
              LabelField('PAN', _pan,
                  capitals: true, onChanged: _read, error: _tried ? _panError : null),
            ]),
          ]),
          const SizedBox(height: 14),
          if (_asking)
            LabelField('Note for the desk', _note,
                hint: 'Anything they should know', onChanged: _read)
          else
            RowGroup(children: [
              CompactRow(
                leading: IconTile(
                    _pdf != null ? Icons.check_rounded : Icons.upload_file_rounded,
                    tone: _pdf != null
                        ? Tone.green
                        : _tried ? Tone.red : Tone.amber,
                    size: 40),
                title: _pdf != null ? 'Quotation PDF added' : 'Add the quotation PDF',
                text: _pdf?.name ?? 'Choose the file from this phone',
                textColor: _pdf == null && _tried ? AppColors.red : null,
                onTap: () async {
                  final file = await SampleScope.of(context).choosePdf(q.customer);
                  if (file != null && mounted) setState(() => _pdf = file);
                }),
            ]),
        ],
      );

  Widget _machine(QuoteLine l) {
    final price = l.price ?? 0;
    void count(int by) => setState(() => l.count += by);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(l.model, style: AppText.title)),
          IconButton(
              tooltip: l.count == 1 ? 'Remove' : 'One less',
              onPressed: l.count > 1
                  ? () => count(-1)
                  : q.lines.length > 1
                      ? () => setState(() {
                            q.lines.remove(l);
                            _prices.remove(l)?.dispose();
                          })
                      : null,
              icon: Icon(l.count == 1 && q.lines.length > 1
                  ? Icons.delete_outline_rounded
                  : Icons.remove_circle_outline_rounded)),
          Text('${l.count}', style: AppText.section),
          IconButton(
              tooltip: 'One more',
              onPressed: () => count(1),
              icon: const Icon(Icons.add_circle_outline_rounded)),
        ]),
        LabelField('Price for one', _prices[l]!,
            money: true,
            onChanged: _read,
            help: price == 0 ? null : shortRupees(price),
            error: _tried && price == 0 ? 'Enter the price' : null),
      ]),
    );
  }

  /// Closed, it says what is inside. Open, it can be changed.
  Widget _part(_Part part, IconData icon, String title, String inside,
      String? wrong, List<Widget> fields) {
    final open = _open.contains(part);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CompactRow(
        leading: IconTile(icon,
            tone: wrong == null ? Tone.blue : Tone.red, size: 40),
        title: title,
        text: wrong ?? inside,
        textColor: wrong == null ? null : AppColors.red,
        onTap: () =>
            setState(() => open ? _open.remove(part) : _open.add(part)),
        trailing: Icon(
            open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
            color: AppColors.inkMuted)),
      if (open)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: fields)),
    ]);
  }

  Widget _choice(String label, String yes, String no, bool value,
          ValueChanged<bool> onTap) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppText.row),
          const SizedBox(height: 6),
          PillRow([yes, no],
              selected: value ? yes : no, onTap: (n) => onTap(n == yes)),
        ]),
      );
}
