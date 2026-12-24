use std::process::{Command, Output};

fn run(args: &[&str]) -> Output {
    Command::new(env!("CARGO_BIN_EXE_crc-lab"))
        .env("RUST_LOG", "info")
        .args(args)
        .output()
        .unwrap()
}

#[test]
fn generated_batch_keeps_logs_out_of_tsv() {
    let output = run(&["--tsv", "--seed", "6"]);
    assert!(output.status.success());
    let table = String::from_utf8(output.stdout).unwrap();
    assert_eq!(table.lines().count(), 31);
    assert!(
        table
            .lines()
            .skip(1)
            .all(|s| s.split('\t').next_back().unwrap().len() == 1000)
    );
    assert!(String::from_utf8(output.stderr).unwrap().contains("seed=6"));
}

#[test]
fn supplied_bits_pass_through_ioc() {
    let output = run(&["-v", "12", "-b", "1101011011", "-k", "10", "--tsv"]);
    assert!(output.status.success());
    assert!(
        String::from_utf8(output.stdout)
            .unwrap()
            .contains("\t1110\t14\t0\t0xD\t")
    );
}

#[test]
fn invalid_options_and_data_fail() {
    for args in [
        &["-v", "0"][..],
        &["-v", "31"],
        &["-b", "1a0"],
        &["-b", ""],
        &["-b", "10", "-k", "3"],
        &["-b", "10", "--seed", "6"],
        &["--degree-30", "-v", "2"],
        &["-k", "0"],
    ] {
        let output = run(args);
        assert!(!output.status.success(), "{args:?}");
        assert!(!output.stderr.is_empty());
    }
}
