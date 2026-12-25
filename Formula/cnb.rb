class Cnb < Formula
  desc "Command-line interface for CNB (cnb.cool) and cloud workspaces"
  homepage "https://github.com/lbyxiaolizi/cnb-cli"
  license "MIT"

  livecheck do
    url :homepage
    strategy :github_latest
  end

  head do
    url "https://github.com/lbyxiaolizi/cnb-cli.git", branch: "main"
    depends_on "rust" => :build
  end

  on_macos do
    on_arm do
      url "https://github.com/lbyxiaolizi/cnb-cli/releases/download/v0.2.0/cnb-v0.2.0-aarch64-apple-darwin.tar.gz"
      sha256 "6d0ecd92d908543b6d6bdcc5783f8415edd3a202a85fbdf07e884c9e7368a91c"
    end

    on_intel do
      url "https://github.com/lbyxiaolizi/cnb-cli/releases/download/v0.2.0/cnb-v0.2.0-x86_64-apple-darwin.tar.gz"
      sha256 "9ef9f1fc1fa9191c87ca04efd7d87667e3bfc77cc9a8b4a79aebec0c21d88da2"
    end
  end

  on_linux do
    on_arm do
      url "https://github.com/lbyxiaolizi/cnb-cli/releases/download/v0.2.0/cnb-v0.2.0-aarch64-unknown-linux-musl.tar.gz"
      sha256 "a97fee0ca2c80f9f9e09ed90e05936efda0c7aaa92c106e56da0a09813975f68"
    end

    on_intel do
      url "https://github.com/lbyxiaolizi/cnb-cli/releases/download/v0.2.0/cnb-v0.2.0-x86_64-unknown-linux-musl.tar.gz"
      sha256 "25e88dc0c5dfe2d5610b0cdabcc2e2de73bcb826c7ad7ccb0a9a34622447329c"
    end
  end

  def install
    if build.head?
      system "cargo", "install", *std_cargo_args
      generate_completions_from_executable(bin/"cnb", "completion")
    else
      bin.install "cnb"
      bash_completion.install "completions/cnb.bash" => "cnb"
      zsh_completion.install "completions/_cnb"
      fish_completion.install "completions/cnb.fish"
    end
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/cnb --version")
    assert_match "#compdef cnb", shell_output("#{bin}/cnb completion zsh")

    ENV["CNB_CONFIG_DIR"] = (testpath/"cnb-config").to_s
    system bin/"cnb", "config", "set", "editor", "vim"
    assert_equal "vim\n", shell_output("#{bin}/cnb config get editor")
  end
end
