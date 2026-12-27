//! Tiny C-ABI core used only to measure link cost in the spike.

/// Returns the smallest number of single-item moves to turn `current` into `desired`
/// (length minus the longest increasing subsequence of positions).
#[no_mangle]
pub extern "C" fn beret_plan_moves(current: *const u32, desired: *const u32, len: usize) -> u32 {
    if current.is_null() || desired.is_null() {
        return 0;
    }
    let cur = unsafe { std::slice::from_raw_parts(current, len) };
    let des = unsafe { std::slice::from_raw_parts(desired, len) };
    let pos: Vec<usize> = des.iter().filter_map(|d| cur.iter().position(|c| c == d)).collect();
    let mut tails: Vec<usize> = Vec::new();
    for p in pos {
        match tails.binary_search(&p) {
            Ok(_) => {}
            Err(i) if i == tails.len() => tails.push(p),
            Err(i) => tails[i] = p,
        }
    }
    (len - tails.len()) as u32
}
