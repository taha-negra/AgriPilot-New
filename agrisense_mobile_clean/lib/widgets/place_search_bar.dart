import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../services/place_search_api.dart';
import '../theme/app_colors.dart';

class AgriPlaceSearchBar extends StatefulWidget {
  const AgriPlaceSearchBar({
    super.key,
    required this.onSelected,
    this.near,
    this.hint = 'Rechercher un lieu',
  });

  final ValueChanged<PlaceSearchResult> onSelected;
  final LatLng? near;
  final String hint;

  @override
  State<AgriPlaceSearchBar> createState() => _AgriPlaceSearchBarState();
}

class _AgriPlaceSearchBarState extends State<AgriPlaceSearchBar> {
  final _api = PlaceSearchApi();
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  Timer? _debounce;
  List<PlaceSearchResult> _results = const [];
  bool _isLoading = false;
  bool _isApplyingSelection = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onQueryChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.removeListener(_onQueryChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onQueryChanged() {
    if (_isApplyingSelection) return;
    _debounce?.cancel();
    final query = _controller.text.trim();
    if (query.length < 2) {
      setState(() {
        _results = const [];
        _error = null;
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });
    _debounce = Timer(const Duration(milliseconds: 420), () {
      _search(query);
    });
  }

  Future<void> _search(String query) async {
    try {
      final results = await _api.search(query, near: widget.near);
      if (!mounted || _controller.text.trim() != query) return;
      setState(() {
        _results = results;
        _isLoading = false;
        _error = results.isEmpty ? 'Aucun lieu trouvé' : null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _results = const [];
        _isLoading = false;
        _error = 'Recherche indisponible';
      });
    }
  }

  Future<void> _submitQuery(String query) async {
    final cleanQuery = query.trim();
    if (_results.isNotEmpty) {
      _select(_results.first);
      return;
    }
    if (cleanQuery.length < 2 || _isLoading) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await _api.search(cleanQuery, near: widget.near);
      if (!mounted) return;
      if (results.isNotEmpty) {
        _select(results.first);
        return;
      }
      setState(() {
        _results = const [];
        _error = 'Aucun lieu trouvé';
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _results = const [];
        _error = 'Recherche indisponible';
        _isLoading = false;
      });
    }
  }

  void _select(PlaceSearchResult place) {
    _debounce?.cancel();
    _isApplyingSelection = true;
    _controller.text = place.label;
    _isApplyingSelection = false;
    _focusNode.unfocus();
    setState(() {
      _results = const [];
      _error = null;
      _isLoading = false;
    });
    widget.onSelected(place);
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    _focusNode.requestFocus();
    setState(() {
      _results = const [];
      _error = null;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasText = _controller.text.trim().isNotEmpty;

    return Material(
      color: Colors.white,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(6),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 46,
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                textInputAction: TextInputAction.search,
                onSubmitted: _submitQuery,
                style: TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  hintText: widget.hint,
                  hintStyle: TextStyle(
                    color: AppColors.muted,
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                  ),
                  prefixIcon: Icon(
                    Icons.search,
                    color: AppColors.primaryDark,
                    size: 21,
                  ),
                  suffixIcon: _isLoading
                      ? Padding(
                          padding: EdgeInsets.all(13),
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : hasText
                      ? IconButton(
                          tooltip: 'Effacer',
                          icon: Icon(Icons.close, size: 19),
                          onPressed: _clear,
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.only(top: 12, right: 6),
                ),
              ),
            ),
            if (_results.isNotEmpty || _error != null)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: 230),
                child: _results.isNotEmpty
                    ? ListView.separated(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        itemCount: _results.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1, color: AppColors.border),
                        itemBuilder: (context, index) {
                          final place = _results[index];
                          return InkWell(
                            onTap: () => _select(place),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.near_me_outlined,
                                    color: AppColors.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          place.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: AppColors.primaryDark,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        if (place.subtitle != null)
                                          Text(
                                            place.subtitle!,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: AppColors.muted,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w400,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      )
                    : Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: AppColors.muted,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                style: TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}
