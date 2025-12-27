import 'package:flutter/material.dart';
import 'shimmer_loading.dart';

class ShimmerLoadingList extends StatelessWidget {
  const ShimmerLoadingList({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: 6,
      itemBuilder: (context, index) {
        return const ShimmerLoading(isLoading: true, child: SkeletonCard());
      },
    );
  }
}
