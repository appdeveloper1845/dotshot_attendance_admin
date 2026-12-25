import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../core/responsive/screen_type.dart';

/// Professional, high-performance Shimmer Loading system for DOTSHOT Digital Admin.
class ShimmerLoading extends StatefulWidget {
  final Widget child;
  final bool isLoading;
  final Color? baseColor;
  final Color? highlightColor;
  final Duration duration;

  const ShimmerLoading({
    super.key,
    required this.child,
    this.isLoading = true,
    this.baseColor,
    this.highlightColor,
    this.duration = const Duration(milliseconds: 1500),
  });

  @override
  State<ShimmerLoading> createState() => _ShimmerLoadingState();
}

class _ShimmerLoadingState extends State<ShimmerLoading>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    if (widget.isLoading) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant ShimmerLoading oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLoading != oldWidget.isLoading) {
      if (widget.isLoading) {
        _controller.repeat();
      } else {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isLoading) {
      return widget.child;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultBase = isDark
        ? const Color(0xFF161E30)
        : const Color(0xFFE2E8F0);
    final defaultHighlight = isDark
        ? const Color(0xFF2A3958)
        : const Color(0xFFFFFFFF);

    final base = widget.baseColor ?? defaultBase;
    final highlight = widget.highlightColor ?? defaultHighlight;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            final progress = _controller.value;

            return LinearGradient(
              begin: const Alignment(-1.0, -0.3),
              end: const Alignment(2.0, 0.3),
              colors: [
                base,
                base.withValues(alpha: 0.95),
                highlight,
                base.withValues(alpha: 0.95),
                base,
              ],
              stops: const [0.0, 0.3, 0.5, 0.7, 1.0],
              transform: _SlidingGradientTransform(slidePercent: progress),
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class _SlidingGradientTransform extends GradientTransform {
  final double slidePercent;

  const _SlidingGradientTransform({required this.slidePercent});

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    final translationX = bounds.width * (slidePercent * 3.0 - 1.5);
    return Matrix4.translationValues(translationX, 0.0, 0.0);
  }
}

/// Primitive rectangle block for skeleton loading
class ShimmerBox extends StatelessWidget {
  final double? width;
  final double height;
  final BorderRadiusGeometry? borderRadius;
  final EdgeInsetsGeometry? margin;
  final Color? color;

  const ShimmerBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius,
    this.margin,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fillColor = color ?? (isDark ? const Color(0xFF1C273D) : const Color(0xFFCBD5E1));

    return Container(
      width: width,
      height: height,
      margin: margin,
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: borderRadius ?? AppDimensions.roundedSmall,
      ),
    );
  }
}

/// Primitive circular placeholder for avatar/icon skeletons
class ShimmerCircle extends StatelessWidget {
  final double size;
  final EdgeInsetsGeometry? margin;
  final Color? color;

  const ShimmerCircle({
    super.key,
    required this.size,
    this.margin,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fillColor = color ?? (isDark ? const Color(0xFF1C273D) : const Color(0xFFCBD5E1));

    return Container(
      width: size,
      height: size,
      margin: margin,
      decoration: BoxDecoration(
        color: fillColor,
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Card container wrapper with matching admin card background & borders
class ShimmerCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;

  const ShimmerCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: width,
      height: height,
      margin: margin,
      padding: padding ?? const EdgeInsets.all(AppDimensions.space16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: AppDimensions.roundedLarge,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      child: child,
    );
  }
}

// =============================================================================
// SCREEN SKELETON LOADERS
// =============================================================================

/// Realistic Skeleton for Dashboard
class DashboardSkeleton extends StatelessWidget {
  const DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final screenType = ResponsiveBreakpoints.getScreenType(context);
    final isMobile = screenType == ScreenType.mobile;
    final isTablet = screenType == ScreenType.tablet;

    return ShimmerLoading(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 16 : 28,
          vertical: 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Quick Actions placeholder
            ShimmerCard(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: isMobile ? 10 : 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const ShimmerCircle(size: 20),
                      const SizedBox(width: 8),
                      ShimmerBox(width: 110, height: 14, borderRadius: BorderRadius.circular(4)),
                    ],
                  ),
                  ShimmerBox(width: 120, height: 32, borderRadius: AppDimensions.roundedSmall),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Stat Cards Grid
            _buildStatCardsSkeleton(isMobile, isTablet),

            SizedBox(height: isMobile ? 18 : 22),

            // Chart & Activity Section
            if (screenType == ScreenType.desktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 6,
                    child: _buildChartSkeleton(isMobile),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 4,
                    child: _buildRecentActivitySkeleton(isMobile),
                  ),
                ],
              )
            else ...[
              _buildChartSkeleton(isMobile),
              SizedBox(height: isMobile ? 14 : 16),
              _buildRecentActivitySkeleton(isMobile),
            ],

            SizedBox(height: isMobile ? 18 : 22),

            // Team Attendance Table Skeleton
            _buildTeamAttendanceTableSkeleton(isMobile),

            SizedBox(height: isMobile ? 20 : 28),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCardsSkeleton(bool isMobile, bool isTablet) {
    int crossAxisCount = 4;
    double childAspectRatio = 1.6;
    if (isMobile) {
      crossAxisCount = 2;
      childAspectRatio = 1.35;
    } else if (isTablet) {
      crossAxisCount = 2;
      childAspectRatio = 1.9;
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: isMobile ? 10 : 14,
        mainAxisSpacing: isMobile ? 10 : 14,
        childAspectRatio: childAspectRatio,
      ),
      itemCount: 4,
      itemBuilder: (context, index) {
        return ShimmerCard(
          padding: EdgeInsets.all(isMobile ? 12 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ShimmerBox(width: isMobile ? 70 : 90, height: 12),
                  const ShimmerCircle(size: 28),
                ],
              ),
              ShimmerBox(width: 60, height: 24, borderRadius: BorderRadius.circular(4)),
              ShimmerBox(width: isMobile ? 80 : 110, height: 10),
            ],
          ),
        );
      },
    );
  }

  Widget _buildChartSkeleton(bool isMobile) {
    return ShimmerCard(
      padding: EdgeInsets.all(isMobile ? 14 : AppDimensions.space20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ShimmerBox(width: 150, height: 16),
              ShimmerBox(width: 90, height: 12),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 180,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(7, (i) {
                final heights = [120.0, 90.0, 150.0, 130.0, 110.0, 70.0, 140.0];
                return Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ShimmerBox(
                      width: isMobile ? 18 : 28,
                      height: heights[i],
                      borderRadius: BorderRadius.circular(6),
                    ),
                    const SizedBox(height: 8),
                    ShimmerBox(width: 24, height: 10),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentActivitySkeleton(bool isMobile) {
    return ShimmerCard(
      padding: EdgeInsets.all(isMobile ? 14 : AppDimensions.space20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ShimmerBox(width: 120, height: 16),
              ShimmerBox(width: 60, height: 12),
            ],
          ),
          const SizedBox(height: 16),
          ...List.generate(4, (index) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                const ShimmerCircle(size: 34),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShimmerBox(width: 130, height: 12),
                      const SizedBox(height: 5),
                      ShimmerBox(width: 90, height: 10),
                    ],
                  ),
                ),
                ShimmerBox(width: 55, height: 20, borderRadius: BorderRadius.circular(10)),
              ],
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildTeamAttendanceTableSkeleton(bool isMobile) {
    return ShimmerCard(
      padding: EdgeInsets.all(isMobile ? 14 : AppDimensions.space20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ShimmerBox(width: 180, height: 16),
              ShimmerBox(width: 80, height: 12),
            ],
          ),
          const SizedBox(height: 16),
          ...List.generate(5, (index) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                const ShimmerCircle(size: 32),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShimmerBox(width: 120, height: 12),
                      const SizedBox(height: 4),
                      ShimmerBox(width: 70, height: 10),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: ShimmerBox(width: 80, height: 12),
                ),
                if (!isMobile) ...[
                  Expanded(
                    flex: 2,
                    child: ShimmerBox(width: 70, height: 12),
                  ),
                  Expanded(
                    flex: 2,
                    child: ShimmerBox(width: 70, height: 12),
                  ),
                ],
                ShimmerBox(width: 65, height: 22, borderRadius: BorderRadius.circular(12)),
              ],
            ),
          )),
        ],
      ),
    );
  }
}

/// Realistic Skeleton for Employees page
class EmployeesSkeleton extends StatelessWidget {
  const EmployeesSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBreakpoints.isMobile(context);

    return ShimmerLoading(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 16 : 28,
          vertical: 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Controls Bar
            ShimmerCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: ShimmerBox(height: 38, borderRadius: AppDimensions.roundedMedium),
                  ),
                  const SizedBox(width: 12),
                  ShimmerBox(width: isMobile ? 80 : 130, height: 38, borderRadius: AppDimensions.roundedMedium),
                  const SizedBox(width: 12),
                  ShimmerBox(width: isMobile ? 90 : 140, height: 38, borderRadius: AppDimensions.roundedMedium),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Employee items list/table
            ShimmerCard(
              padding: EdgeInsets.all(isMobile ? 12 : 20),
              child: Column(
                children: List.generate(7, (index) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(
                      children: [
                        const ShimmerCircle(size: 38),
                        const SizedBox(width: 14),
                        Expanded(
                          flex: 4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ShimmerBox(width: 130, height: 13),
                              const SizedBox(height: 5),
                              ShimmerBox(width: 100, height: 10),
                            ],
                          ),
                        ),
                        if (!isMobile) ...[
                          Expanded(
                            flex: 3,
                            child: ShimmerBox(width: 80, height: 12),
                          ),
                          Expanded(
                            flex: 3,
                            child: ShimmerBox(width: 90, height: 12),
                          ),
                          Expanded(
                            flex: 3,
                            child: ShimmerBox(width: 80, height: 22, borderRadius: BorderRadius.circular(12)),
                          ),
                        ],
                        ShimmerBox(width: 60, height: 22, borderRadius: BorderRadius.circular(12)),
                      ],
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Realistic Skeleton for Attendance page
class AttendanceSkeleton extends StatelessWidget {
  const AttendanceSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBreakpoints.isMobile(context);
    final isTablet = ResponsiveBreakpoints.isTablet(context);

    return ShimmerLoading(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 16 : 28,
          vertical: 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Controls Bar
            ShimmerCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: ShimmerBox(height: 38, borderRadius: AppDimensions.roundedMedium),
                  ),
                  const SizedBox(width: 12),
                  ShimmerBox(width: isMobile ? 80 : 140, height: 38, borderRadius: AppDimensions.roundedMedium),
                  const SizedBox(width: 12),
                  ShimmerBox(width: isMobile ? 70 : 110, height: 38, borderRadius: AppDimensions.roundedMedium),
                ],
              ),
            ),

            SizedBox(height: isMobile ? 14 : 16),

            // 4 Stat Cards
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: isMobile ? 2 : (isTablet ? 2 : 4),
                crossAxisSpacing: isMobile ? 10 : 14,
                mainAxisSpacing: isMobile ? 10 : 14,
                childAspectRatio: isMobile ? 1.35 : 1.7,
              ),
              itemCount: 4,
              itemBuilder: (context, index) {
                return ShimmerCard(
                  padding: EdgeInsets.all(isMobile ? 12 : 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          ShimmerBox(width: 70, height: 11),
                          const ShimmerCircle(size: 26),
                        ],
                      ),
                      ShimmerBox(width: 50, height: 22, borderRadius: BorderRadius.circular(4)),
                      ShimmerBox(width: 90, height: 10),
                    ],
                  ),
                );
              },
            ),

            SizedBox(height: isMobile ? 16 : 20),

            // Calendar + Summary
            if (isMobile) ...[
              ShimmerCard(
                height: 260,
                child: ShimmerBox(height: 230, borderRadius: BorderRadius.circular(8)),
              ),
              const SizedBox(height: 14),
              ShimmerCard(
                height: 200,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerBox(width: 120, height: 16),
                    const SizedBox(height: 14),
                    ShimmerBox(height: 120, borderRadius: BorderRadius.circular(8)),
                  ],
                ),
              ),
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 7,
                    child: ShimmerCard(
                      height: 300,
                      child: ShimmerBox(height: 270, borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 3,
                    child: ShimmerCard(
                      height: 300,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ShimmerBox(width: 130, height: 16),
                          const SizedBox(height: 16),
                          ...List.generate(4, (_) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                ShimmerBox(width: 80, height: 12),
                                ShimmerBox(width: 30, height: 12),
                              ],
                            ),
                          )),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

            SizedBox(height: isMobile ? 16 : 22),

            // Records Table
            ShimmerCard(
              padding: EdgeInsets.all(isMobile ? 12 : 20),
              child: Column(
                children: List.generate(5, (_) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      const ShimmerCircle(size: 34),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ShimmerBox(width: 110, height: 12),
                            const SizedBox(height: 4),
                            ShimmerBox(width: 60, height: 10),
                          ],
                        ),
                      ),
                      Expanded(flex: 2, child: ShimmerBox(width: 70, height: 12)),
                      if (!isMobile) ...[
                        Expanded(flex: 2, child: ShimmerBox(width: 60, height: 12)),
                        Expanded(flex: 2, child: ShimmerBox(width: 60, height: 12)),
                      ],
                      ShimmerBox(width: 65, height: 22, borderRadius: BorderRadius.circular(12)),
                    ],
                  ),
                )),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Realistic Skeleton for Leave Requests page
class LeaveRequestsSkeleton extends StatelessWidget {
  const LeaveRequestsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBreakpoints.isMobile(context);

    return ShimmerLoading(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 16 : 28,
          vertical: 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Filter Bar
            ShimmerCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: ShimmerBox(height: 38, borderRadius: AppDimensions.roundedMedium),
                  ),
                  const SizedBox(width: 12),
                  ShimmerBox(width: isMobile ? 80 : 130, height: 38, borderRadius: AppDimensions.roundedMedium),
                  const SizedBox(width: 12),
                  ShimmerBox(width: isMobile ? 80 : 130, height: 38, borderRadius: AppDimensions.roundedMedium),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Leave Request Cards
            ...List.generate(5, (_) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ShimmerCard(
                padding: EdgeInsets.all(isMobile ? 14 : 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const ShimmerCircle(size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ShimmerBox(width: 140, height: 14),
                              const SizedBox(height: 5),
                              ShimmerBox(width: 100, height: 11),
                            ],
                          ),
                        ),
                        ShimmerBox(width: 75, height: 24, borderRadius: BorderRadius.circular(12)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ShimmerBox(height: 12, borderRadius: BorderRadius.circular(3)),
                    const SizedBox(height: 6),
                    ShimmerBox(width: 220, height: 12, borderRadius: BorderRadius.circular(3)),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        ShimmerBox(width: 130, height: 11),
                        Row(
                          children: [
                            ShimmerBox(width: 70, height: 30, borderRadius: BorderRadius.circular(6)),
                            const SizedBox(width: 8),
                            ShimmerBox(width: 70, height: 30, borderRadius: BorderRadius.circular(6)),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )),
          ],
        ),
      ),
    );
  }
}

/// Realistic Skeleton for Tasks page
class TasksSkeleton extends StatelessWidget {
  const TasksSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final screenType = ResponsiveBreakpoints.getScreenType(context);
    final isMobile = screenType == ScreenType.mobile;
    final isDesktop = screenType == ScreenType.desktop;

    return ShimmerLoading(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 12 : 28,
          vertical: isMobile ? 12 : 19,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Filter Bar
            ShimmerCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: ShimmerBox(height: 38, borderRadius: AppDimensions.roundedMedium),
                  ),
                  const SizedBox(width: 12),
                  ShimmerBox(width: isMobile ? 80 : 130, height: 38, borderRadius: AppDimensions.roundedMedium),
                  const SizedBox(width: 12),
                  ShimmerBox(width: isMobile ? 90 : 130, height: 38, borderRadius: AppDimensions.roundedMedium),
                ],
              ),
            ),

            SizedBox(height: isMobile ? 10 : 16),

            // Task cards grid/list
            if (isDesktop)
              Column(
                children: List.generate(3, (_) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Expanded(child: _buildTaskCardSkeleton(isMobile)),
                      const SizedBox(width: 12),
                      Expanded(child: _buildTaskCardSkeleton(isMobile)),
                    ],
                  ),
                )),
              )
            else
              Column(
                children: List.generate(5, (_) => Padding(
                  padding: EdgeInsets.only(bottom: isMobile ? 8 : 12),
                  child: _buildTaskCardSkeleton(isMobile),
                )),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskCardSkeleton(bool isMobile) {
    return ShimmerCard(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ShimmerBox(width: 160, height: 14),
              ShimmerBox(width: 65, height: 22, borderRadius: BorderRadius.circular(11)),
            ],
          ),
          const SizedBox(height: 8),
          ShimmerBox(height: 11, borderRadius: BorderRadius.circular(3)),
          const SizedBox(height: 5),
          ShimmerBox(width: 180, height: 11, borderRadius: BorderRadius.circular(3)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const ShimmerCircle(size: 24),
                  const SizedBox(width: 8),
                  ShimmerBox(width: 90, height: 11),
                ],
              ),
              ShimmerBox(width: 75, height: 11),
            ],
          ),
        ],
      ),
    );
  }
}

/// Realistic Skeleton for EOD Reports page
class EodReportsSkeleton extends StatelessWidget {
  const EodReportsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBreakpoints.isMobile(context);

    return ShimmerLoading(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 16 : 28,
          vertical: 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Filter Bar
            ShimmerCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: ShimmerBox(height: 38, borderRadius: AppDimensions.roundedMedium),
                  ),
                  const SizedBox(width: 12),
                  ShimmerBox(width: isMobile ? 90 : 160, height: 38, borderRadius: AppDimensions.roundedMedium),
                  const SizedBox(width: 12),
                  ShimmerBox(width: isMobile ? 70 : 100, height: 38, borderRadius: AppDimensions.roundedMedium),
                ],
              ),
            ),

            SizedBox(height: isMobile ? 14 : 16),

            // EOD rows or cards
            ShimmerCard(
              padding: EdgeInsets.all(isMobile ? 12 : 20),
              child: Column(
                children: List.generate(6, (_) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      const ShimmerCircle(size: 36),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ShimmerBox(width: 120, height: 13),
                            const SizedBox(height: 4),
                            ShimmerBox(width: 80, height: 10),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ShimmerBox(width: 80, height: 18, borderRadius: BorderRadius.circular(4)),
                            const SizedBox(height: 4),
                            ShimmerBox(height: 11, borderRadius: BorderRadius.circular(3)),
                          ],
                        ),
                      ),
                      if (!isMobile) ...[
                        const SizedBox(width: 12),
                        ShimmerBox(width: 80, height: 11),
                      ],
                    ],
                  ),
                )),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Realistic Skeleton for Chat / Messages conversation list (left panel)
class ChatListSkeleton extends StatelessWidget {
  const ChatListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerLoading(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          children: List.generate(6, (index) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  const ShimmerCircle(size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ShimmerBox(width: 110, height: 13),
                            ShimmerBox(width: 40, height: 10),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ShimmerBox(height: 11, borderRadius: BorderRadius.circular(3)),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}

/// Realistic Skeleton for Chat message bubbles (right panel)
class ChatMessagesSkeleton extends StatelessWidget {
  const ChatMessagesSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerLoading(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: ShimmerBox(
                width: 240,
                height: 52,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: ShimmerBox(
                width: 210,
                height: 48,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: ShimmerBox(
                width: 280,
                height: 68,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: ShimmerBox(
                width: 170,
                height: 44,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Realistic Skeleton for Notifications page
class NotificationsSkeleton extends StatelessWidget {
  const NotificationsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBreakpoints.isMobile(context);

    return ShimmerLoading(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 16 : 28,
          vertical: 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Filter chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(5, (index) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ShimmerBox(
                    width: index == 0 ? 55 : (index == 1 ? 95 : 85),
                    height: 32,
                    borderRadius: BorderRadius.circular(16),
                  ),
                )),
              ),
            ),

            const SizedBox(height: 16),

            // Notification Cards
            ...List.generate(6, (_) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ShimmerCard(
                padding: EdgeInsets.all(isMobile ? 14 : 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ShimmerCircle(size: 38),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              ShimmerBox(width: 150, height: 14),
                              ShimmerBox(width: 60, height: 10),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ShimmerBox(height: 11, borderRadius: BorderRadius.circular(3)),
                          const SizedBox(height: 4),
                          ShimmerBox(width: 200, height: 11, borderRadius: BorderRadius.circular(3)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            )),
          ],
        ),
      ),
    );
  }
}

/// Realistic Skeleton for Employee Profile Details dialog
class EmployeeProfileDialogSkeleton extends StatelessWidget {
  const EmployeeProfileDialogSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerLoading(
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: AppDimensions.roundedLarge,
        ),
        child: Container(
          width: 540,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Avatar
              const ShimmerCircle(size: 80),
              const SizedBox(height: 16),
              ShimmerBox(width: 160, height: 18),
              const SizedBox(height: 8),
              ShimmerBox(width: 100, height: 12),
              const SizedBox(height: 24),

              // Details Grid
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: AppDimensions.roundedMedium,
                  border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                ),
                child: Column(
                  children: List.generate(4, (_) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        ShimmerBox(width: 100, height: 12),
                        ShimmerBox(width: 140, height: 12),
                      ],
                    ),
                  )),
                ),
              ),
              const SizedBox(height: 24),

              // Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ShimmerBox(width: 90, height: 36, borderRadius: BorderRadius.circular(8)),
                  const SizedBox(width: 12),
                  ShimmerBox(width: 110, height: 36, borderRadius: BorderRadius.circular(8)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
