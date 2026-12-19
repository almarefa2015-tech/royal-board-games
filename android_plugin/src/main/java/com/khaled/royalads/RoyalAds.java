package com.khaled.royalads;

import android.app.Activity;
import androidx.annotation.NonNull;
import androidx.collection.ArraySet;

import com.google.android.gms.ads.AdError;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.FullScreenContentCallback;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.appopen.AppOpenAd;
import com.google.android.gms.ads.interstitial.InterstitialAd;
import com.google.android.gms.ads.interstitial.InterstitialAdLoadCallback;
import com.google.android.gms.ads.rewarded.RewardedAd;
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.Set;

/** Minimal AdMob bridge for Royal Board Games: interstitial + rewarded. */
public class RoyalAds extends GodotPlugin {
    private InterstitialAd interstitial;
    private RewardedAd rewarded;
    private AppOpenAd appOpen;
    private boolean started = false;

    public RoyalAds(Godot godot) { super(godot); }

    @NonNull @Override public String getPluginName() { return "RoyalAds"; }

    @NonNull @Override public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> s = new ArraySet<>();
        s.add(new SignalInfo("initialized"));
        s.add(new SignalInfo("interstitial_loaded"));
        s.add(new SignalInfo("interstitial_closed"));
        s.add(new SignalInfo("rewarded_loaded"));
        s.add(new SignalInfo("rewarded_earned"));
        s.add(new SignalInfo("rewarded_closed"));
        s.add(new SignalInfo("app_open_loaded"));
        s.add(new SignalInfo("app_open_closed"));
        s.add(new SignalInfo("ad_failed", String.class, String.class));
        return s;
    }

    private void ui(Runnable r) {
        Activity a = getActivity();
        if (a != null) a.runOnUiThread(r);
    }

    @UsedByGodot public void init() {
        ui(() -> {
            if (started) { emitSignal("initialized"); return; }
            MobileAds.initialize(getActivity(), status -> {
                started = true;
                emitSignal("initialized");
            });
        });
    }

    @UsedByGodot public void loadInterstitial(String unitId) {
        ui(() -> InterstitialAd.load(getActivity(), unitId, new AdRequest.Builder().build(),
            new InterstitialAdLoadCallback() {
                @Override public void onAdLoaded(@NonNull InterstitialAd ad) {
                    interstitial = ad;
                    emitSignal("interstitial_loaded");
                }
                @Override public void onAdFailedToLoad(@NonNull LoadAdError e) {
                    interstitial = null;
                    emitSignal("ad_failed", "interstitial", e.getMessage());
                }
            }));
    }

    @UsedByGodot public boolean isInterstitialReady() { return interstitial != null; }

    @UsedByGodot public void showInterstitial() {
        ui(() -> {
            if (interstitial == null) { emitSignal("interstitial_closed"); return; }
            InterstitialAd ad = interstitial;
            interstitial = null;
            ad.setFullScreenContentCallback(new FullScreenContentCallback() {
                @Override public void onAdDismissedFullScreenContent() { emitSignal("interstitial_closed"); }
                @Override public void onAdFailedToShowFullScreenContent(@NonNull AdError e) {
                    emitSignal("ad_failed", "interstitial", e.getMessage());
                    emitSignal("interstitial_closed");
                }
            });
            ad.show(getActivity());
        });
    }

    @UsedByGodot public void loadRewarded(String unitId) {
        ui(() -> RewardedAd.load(getActivity(), unitId, new AdRequest.Builder().build(),
            new RewardedAdLoadCallback() {
                @Override public void onAdLoaded(@NonNull RewardedAd ad) {
                    rewarded = ad;
                    emitSignal("rewarded_loaded");
                }
                @Override public void onAdFailedToLoad(@NonNull LoadAdError e) {
                    rewarded = null;
                    emitSignal("ad_failed", "rewarded", e.getMessage());
                }
            }));
    }

    @UsedByGodot public boolean isRewardedReady() { return rewarded != null; }

    @UsedByGodot public void showRewarded() {
        ui(() -> {
            if (rewarded == null) { emitSignal("rewarded_closed"); return; }
            RewardedAd ad = rewarded;
            rewarded = null;
            ad.setFullScreenContentCallback(new FullScreenContentCallback() {
                @Override public void onAdDismissedFullScreenContent() { emitSignal("rewarded_closed"); }
                @Override public void onAdFailedToShowFullScreenContent(@NonNull AdError e) {
                    emitSignal("ad_failed", "rewarded", e.getMessage());
                    emitSignal("rewarded_closed");
                }
            });
            ad.show(getActivity(), item -> emitSignal("rewarded_earned"));
        });
    }

    @UsedByGodot public void loadAppOpen(String unitId) {
        ui(() -> AppOpenAd.load(getActivity(), unitId, new AdRequest.Builder().build(),
            new AppOpenAd.AppOpenAdLoadCallback() {
                @Override public void onAdLoaded(@NonNull AppOpenAd ad) {
                    appOpen = ad;
                    emitSignal("app_open_loaded");
                }
                @Override public void onAdFailedToLoad(@NonNull LoadAdError e) {
                    appOpen = null;
                    emitSignal("ad_failed", "app_open", e.getMessage());
                }
            }));
    }

    @UsedByGodot public boolean isAppOpenReady() { return appOpen != null; }

    @UsedByGodot public void showAppOpen() {
        ui(() -> {
            if (appOpen == null) { emitSignal("app_open_closed"); return; }
            AppOpenAd ad = appOpen;
            appOpen = null;
            ad.setFullScreenContentCallback(new FullScreenContentCallback() {
                @Override public void onAdDismissedFullScreenContent() { emitSignal("app_open_closed"); }
                @Override public void onAdFailedToShowFullScreenContent(@NonNull AdError e) {
                    emitSignal("ad_failed", "app_open", e.getMessage());
                    emitSignal("app_open_closed");
                }
            });
            ad.show(getActivity());
        });
    }
}
