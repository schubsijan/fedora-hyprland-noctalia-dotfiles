# Rust über rustup (nicht dnf-rust): ~/.cargo/bin in den PATH.
# rustup-init legt diese Datei sonst ohne Prüfung lokal an; die Prüfung
# verhindert einen Fehler auf Systemen ohne rustup.
if test -f $HOME/.cargo/env.fish
    source $HOME/.cargo/env.fish
end
