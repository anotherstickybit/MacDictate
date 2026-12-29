if [[ -x .build/cargo/bin/cargo ]]; then
  export RUSTUP_HOME="$PWD/.build/rust" CARGO_HOME="$PWD/.build/cargo" PATH="$PWD/.build/cargo/bin:$PATH"
fi
export MACOSX_DEPLOYMENT_TARGET=14.0
