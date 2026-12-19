// Use OTP directly so the smoke test builds without downloading packages.
@external(erlang, "io", "put_chars")
fn put_chars(text: String) -> Nil

pub fn main() {
  put_chars("Hello, world!\n")
}
