import 'package:flutter/material.dart';

import '../core/i18n/strings.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// A server-paged list: loads page 1, then the next page as the end comes
/// into view. Pull to refresh starts over. Call [PagedListState.reload] when
/// the query changes.
class PagedList<T> extends StatefulWidget {
  const PagedList({
    super.key,
    required this.load,
    required this.itemBuilder,
    required this.empty,
    this.header,
  });

  final Future<Paged<T>> Function(int page) load;
  final Widget Function(BuildContext context, T row) itemBuilder;
  final Widget empty;

  /// Shown above the rows, given the total match count.
  final Widget Function(int total)? header;

  @override
  State<PagedList<T>> createState() => PagedListState<T>();
}

class PagedListState<T> extends State<PagedList<T>> {
  final _rows = <T>[];
  int _page = 0;
  int _total = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;

  /// Bumped on reload, so a slow answer to an older query is dropped.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _next();
  }

  Future<void> reload() async {
    _generation++;
    setState(() {
      _rows.clear();
      _page = 0;
      _total = 0;
      _hasMore = true;
      _loading = false;
      _error = null;
    });
    await _next();
  }

  Future<void> _next() async {
    if (_loading || !_hasMore) return;
    final gen = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.load(_page + 1);
      if (!mounted || gen != _generation) return;
      setState(() {
        _rows.addAll(page.docs);
        _page = page.page;
        _total = page.totalDocs;
        _hasMore = page.hasNextPage;
      });
    } catch (e) {
      if (mounted && gen == _generation) setState(() => _error = e);
    } finally {
      if (mounted && gen == _generation) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_rows.isEmpty && _error != null) {
      return ErrorRetry(error: _error!, onRetry: reload);
    }
    if (_rows.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final head = widget.header;
    return RefreshIndicator(
      onRefresh: reload,
      child: _rows.isEmpty
          ? ListView(children: [widget.empty])
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: AppSpace.x6l),
              itemCount: _rows.length + (head != null ? 1 : 0) + 1,
              itemBuilder: (context, i) {
                if (head != null) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.page,
                        AppSpace.sm,
                        AppSpace.page,
                        AppSpace.xs,
                      ),
                      child: head(_total),
                    );
                  }
                  i -= 1;
                }
                if (i < _rows.length) {
                  return widget.itemBuilder(context, _rows[i]);
                }
                // The footer: fetch more when it scrolls into view.
                if (_hasMore && !_loading && _error == null) {
                  WidgetsBinding.instance.addPostFrameCallback((_) => _next());
                }
                return Padding(
                  padding: const EdgeInsets.all(AppSpace.x3l),
                  child: Center(
                    child: _error != null
                        ? TextButton(
                            onPressed: _next,
                            child: Text(S.of(context).tryAgain),
                          )
                        : _hasMore
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            S.of(context).loadMore(_rows.length, _total),
                            style: sans(
                              fontSize: AppFont.body,
                              color: context.colors.muted,
                            ),
                          ),
                  ),
                );
              },
            ),
    );
  }
}
