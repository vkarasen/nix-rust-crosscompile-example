use rayon::prelude::*;

fn main() {
    println!("Hello, Rust world!");
    println!("This is a cross-compilable Rust project built with Nix!");

    // Test rayon parallel processing (which uses pthreads)
    let numbers: Vec<i32> = (1..=10).collect();

    println!("Processing numbers in parallel using rayon (pthreads)...");
    let squares: Vec<i32> = numbers
        .par_iter()
        .map(|x| {
            println!("Processing {} on thread {:?}", x, std::thread::current().id());
            x * x
        })
        .collect();

    println!("Original numbers: {:?}", numbers);
    println!("Squared numbers: {:?}", squares);

    // Sum in parallel
    let sum: i32 = squares.par_iter().sum();
    println!("Sum of squares (computed in parallel): {}", sum);
}
