import 'package:mindpilot/export.dart';

/// Non-intrusive AdMob banner shown only to free (non-Pro) users.
class AdBannerWidget extends StatefulWidget {
  const AdBannerWidget({super.key});

  @override
  State<AdBannerWidget> createState() => _AdBannerWidgetState();
}

class _AdBannerWidgetState extends State<AdBannerWidget> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadBannerIfNeeded());
  }

  void _loadBannerIfNeeded() {
    if (!mounted) return;
    final isPro = context.read<AppAuthProvider>().isPro;
    if (isPro) return;

    final adUnitId = AdService.instance.bannerAdUnitId;
    if (adUnitId == null || adUnitId.isEmpty) {
      safePrint('AdBannerWidget: No banner ad unit ID configured.');
      return;
    }

    final banner = BannerAd(
      adUnitId: adUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() {
            _bannerAd = ad as BannerAd;
            _isLoaded = true;
          });
        },
        onAdFailedToLoad: (ad, error) {
          safePrint('AdBannerWidget: Banner failed to load: $error');
          ad.dispose();
        },
      ),
    );
    banner.load();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPro = context.watch<AppAuthProvider>().isPro;
    if (isPro || !_isLoaded || _bannerAd == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: SizedBox(
          width: _bannerAd!.size.width.toDouble(),
          height: _bannerAd!.size.height.toDouble(),
          child: AdWidget(ad: _bannerAd!),
        ),
      ),
    );
  }
}
