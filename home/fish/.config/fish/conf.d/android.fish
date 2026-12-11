# Android-Entwicklung (Tauri): Pfade zu Java, SDK und NDK.
# Android Studio liegt als Tarball in ~/.local/opt (aktualisiert sich selbst),
# das SDK installiert dessen SDK Manager nach ~/Android/Sdk.
# Guards, damit auf Systemen ohne Android Studio nichts Falsches gesetzt wird.

# Java bringt Android Studio mit (jbr), kein eigenes JDK nötig
if test -d $HOME/.local/opt/android-studio/jbr
    set -gx JAVA_HOME $HOME/.local/opt/android-studio/jbr
end

if test -d $HOME/Android/Sdk
    set -gx ANDROID_HOME $HOME/Android/Sdk
    # adb & Co. direkt aufrufbar
    fish_add_path -g $ANDROID_HOME/platform-tools

    # Neueste installierte NDK-Version (Ordnernamen sind Versionsnummern)
    if test -d $ANDROID_HOME/ndk
        set -l ndk (ls -1 $ANDROID_HOME/ndk | sort -V | tail -n1)
        test -n "$ndk"; and set -gx NDK_HOME $ANDROID_HOME/ndk/$ndk
    end
end
