use crc_lab::{
    application::{BitSource, Experiment, LAB_LENGTH},
    domain::{BitError, CRC30_ALTERNATIVE, VARIANTS},
    infrastructure::RandomBits,
};
use std::sync::Arc;

#[test]
fn worked_example_from_pages_four_and_five() {
    let generator = VARIANTS[11].generator;
    let message = [1, 1, 0, 1, 0, 1, 1, 0, 1, 1];
    let frame = generator.encode(&message, 10).unwrap();
    assert_eq!(generator.divisor(), 0b10011);
    assert_eq!(frame.crc(), 0b1110);
    assert_eq!(frame.bits(), &[1, 1, 0, 1, 0, 1, 1, 0, 1, 1, 1, 1, 1, 0]);
    assert_eq!(generator.syndrome(frame.bits()), Ok(0));
    assert_eq!(generator.syndrome(&message), Ok(0b1011));
}

// Независимая проверка делением в столбик поверх массива коэффициентов.
fn long_division(bits: &[u8], divisor: u128) -> Vec<u8> {
    let divisor: Vec<_> = format!("{divisor:b}").bytes().map(|b| b - b'0').collect();
    let mut work = bits.to_vec();
    work.resize(bits.len() + divisor.len() - 1, 0);
    for i in 0..bits.len() {
        if work[i] == 1 {
            for (j, bit) in divisor.iter().enumerate() {
                work[i + j] ^= bit;
            }
        }
    }
    work.split_off(bits.len())
}

#[test]
fn all_polynomials_match_long_division() {
    for variant in VARIANTS.into_iter().chain([CRC30_ALTERNATIVE]) {
        let g = variant.generator;
        for k in [1, 3, 8, 63, 64, 65, LAB_LENGTH] {
            let bits = RandomBits(k as u64).read(k);
            let frame = g.encode(&bits, k).unwrap();
            assert_eq!(&frame.bits()[..k], bits);
            assert_eq!(&frame.bits()[k..], long_division(&bits, g.divisor()));
            assert_eq!(g.syndrome(frame.bits()), Ok(0));
            assert_eq!(g.checksum(frame.bits(), k + g.width()), Ok(0));
        }
    }
}

#[test]
fn every_single_bit_error_including_crc_is_detected() {
    for v in VARIANTS.into_iter().chain([CRC30_ALTERNATIVE]) {
        let g = v.generator;
        let frame = g.encode(&[0, 0, 1, 0, 1], 5).unwrap();
        let mut bits = frame.bits().to_vec();
        for i in 0..bits.len() {
            bits[i] ^= 1;
            assert_ne!(g.syndrome(&bits).unwrap(), 0, "{} bit {i}", v.name);
            bits[i] ^= 1;
        }
    }
}

#[test]
fn zero_crc_keeps_full_width() {
    for v in VARIANTS {
        let frame = v.generator.encode(&[0; 7], 7).unwrap();
        assert_eq!(frame.bits(), vec![0; 7 + v.generator.width()]);
    }
}

#[test]
fn explicit_length_and_binary_alphabet_are_checked() {
    let g = VARIANTS[0].generator;
    assert_eq!(g.checksum(&[], 0), Err(BitError::Empty));
    assert_eq!(
        g.checksum(&[1, 0], 1),
        Err(BitError::Length {
            expected: 1,
            actual: 2
        })
    );
    assert_eq!(
        g.checksum(&[0, 2], 2),
        Err(BitError::Invalid {
            position: 2,
            value: 2
        })
    );
    assert!(g.syndrome(&[0, 255]).is_err());
}

#[test]
fn reproducible_experiment_covers_all_numbers() {
    let experiment = Experiment::new(Arc::new(RandomBits(6)));
    let batch = experiment.run(&VARIANTS, LAB_LENGTH).unwrap();
    assert_eq!(batch.message.len(), 1000);
    assert_eq!(batch.message, RandomBits(6).read(1000));
    assert_ne!(batch.message, RandomBits(7).read(1000));
    assert_eq!(batch.results.len(), 30);
    for (i, row) in batch.results.into_iter().enumerate() {
        assert_eq!(row.variant.number as usize, i + 1);
        assert_eq!(row.syndrome, 0);
        assert_ne!(row.damaged_syndrome, 0);
    }
}

#[test]
fn all_sixty_four_bits_can_be_significant() {
    let g = VARIANTS[29].generator;
    assert_eq!(g.width(), 64);
    assert_eq!(g.divisor(), 0x1_42F0_E1EB_A9EA_3693);
    // Для № 18 остаток от x^64 равен 0x1B. Сдвиг на 59 даёт степень 63.
    let mut bits = [0; 60];
    bits[0] = 1;
    assert_eq!(VARIANTS[17].generator.checksum(&bits, 60), Ok(0x1B << 59));
}

#[test]
fn variant_27_has_two_explicit_interpretations() {
    assert_eq!(VARIANTS[26].generator.divisor(), 0x1_2030_B9C7);
    assert_eq!(CRC30_ALTERNATIVE.generator.divisor(), 0x6030_B9C7);
}
