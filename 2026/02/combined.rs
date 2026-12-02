const COLORS: [char; 6] = ['r', 'o', 'y', 'g', 'b', 'v'];
const N: usize = 6;

const fn build_matrix() -> [[usize; N]; N] {
    let mut m = [[0; N]; N];
    let mut i = 0;
    while i < N {
        let mut j = 0;
        while j < N {
            let mut k = 0;
            while COLORS[(i + 1 + k) % N] != COLORS[j] {
                k += 1;
            }
            m[i][j] = k + 1;
            j += 1;
        }
        i += 1;
    }
    m
}

const fn bcolor_to_idx(color: u8) -> usize {
    match color {
        b'r' => 0,
        b'o' => 1,
        b'y' => 2,
        b'g' => 3,
        b'b' => 4,
        b'v' => 5,
        _ => unsafe { std::hint::unreachable_unchecked() },
    }
}

const MATRIX: [[usize; 6]; 6] = build_matrix();

fn main() {
    let path = std::env::args()
        .nth(1)
        .unwrap_or_else(|| "input.txt".to_string());
    let program_buf = std::fs::read(path).unwrap();

    let mut total_counts = [0usize; 6];
    let mut total_length = 0;

    let mut prev = b'r';

    for p in program_buf.iter().copied() {
        if p == b'\n' {
            break;
        }
        total_counts[bcolor_to_idx(p)] += 1;
        total_length += MATRIX[bcolor_to_idx(prev)][bcolor_to_idx(p)];
        prev = p;
    }

    println!("p1: {total_length}");

    let mut prev = bcolor_to_idx(b'r');
    let mut max_length = 0;

    while let Some(next) = (0..N)
        .rev()
        .filter(|&c| total_counts[c] > 0)
        .max_by_key(|&c| MATRIX[prev][c])
    {
        max_length += MATRIX[prev][next];
        total_counts[next] -= 1;
        prev = next;
    }
    println!("p2: {max_length}");
}
