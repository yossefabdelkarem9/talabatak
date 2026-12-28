import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../data/backend.dart';
import 'common.dart';

/// Shows live data with its loading and error states in one place.
///
/// The stream is opened once and kept until [id] changes, so rebuilding the
/// screen never reopens (and never pays for) the same query twice.
class StreamView<T> extends StatefulWidget {
  const StreamView({
    super.key,
    required this.stream,
    required this.builder,
    this.id,
    this.loading = const LoadingView(),
  });

  final Stream<T> Function() stream;
  final Widget Function(BuildContext context, T data) builder;
  final Object? id;
  final Widget loading;

  @override
  State<StreamView<T>> createState() => _StreamViewState<T>();
}

class _StreamViewState<T> extends State<StreamView<T>> {
  StreamSubscription<T>? _sub;
  AppException? _error;
  T? _data;
  bool _hasData = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void didUpdateWidget(StreamView<T> old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) _open();
  }

  void _open() {
    _sub?.cancel();
    _error = null;
    _hasData = false;
    _sub = widget.stream().listen(
          (data) => setState(() {
            _data = data;
            _hasData = true;
            _error = null;
          }),
          onError: (Object e, StackTrace s) {
            if (mounted) setState(() => _error = toAppException(e, s));
          },
        );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) return MessageView.error(_error!.message, onRetry: () => setState(_open));
    return _hasData ? widget.builder(context, _data as T) : widget.loading;
  }
}

/// A list that loads the next page as the person scrolls, with pull to refresh.
class PagedList<T> extends StatefulWidget {
  const PagedList({
    super.key,
    required this.pager,
    required this.itemBuilder,
    required this.empty,
    this.header,
    this.id,
    this.padding = const EdgeInsets.all(16),
  });

  final Pager<T> Function() pager;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Widget empty;
  final Widget? header;
  final Object? id;
  final EdgeInsets padding;

  @override
  State<PagedList<T>> createState() => PagedListState<T>();
}

class PagedListState<T> extends State<PagedList<T>> {
  late Pager<T> _pager;
  List<T> _items = [];
  AppException? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void didUpdateWidget(PagedList<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) refresh();
  }

  Future<void> refresh() async {
    _pager = widget.pager();
    _loading = false;
    await _load(replace: true);
  }

  Future<void> _load({bool replace = false}) async {
    if (_loading) return;
    final pager = _pager;
    setState(() {
      _loading = true;
      _error = null;
      if (replace) _items = [];
    });
    try {
      final next = await pager.next();
      if (!mounted || pager != _pager) return;
      setState(() => _items = [..._items, ...next]);
    } on AppException catch (e) {
      if (mounted && pager == _pager) setState(() => _error = e);
    } finally {
      if (mounted && pager == _pager) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final header = widget.header;
    final offset = header == null ? 0 : 1;
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView.separated(
        padding: widget.padding,
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _items.length + offset + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          if (header != null && i == 0) return header;
          final index = i - offset;
          if (index < _items.length) return widget.itemBuilder(context, _items[index]);
          return _footer();
        },
      ),
    );
  }

  Widget _footer() {
    if (_error != null) return MessageView.error(_error!.message, onRetry: _load);
    if (_loading) return const LoadingView();
    if (_items.isEmpty) return widget.empty;
    if (_pager.hasMore) {
      // Built only when it scrolls into view.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
      return const LoadingView();
    }
    return const SizedBox.shrink();
  }
}
