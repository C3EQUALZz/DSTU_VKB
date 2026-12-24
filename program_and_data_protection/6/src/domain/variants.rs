use super::Generator;

#[derive(Debug, Clone, Copy)]
pub struct Variant {
    pub number: u8,
    pub name: &'static str,
    pub generator: Generator,
}

const fn variant(number: u8, name: &'static str, powers: &[u8]) -> Variant {
    Variant {
        number,
        name,
        generator: Generator::from_powers(powers),
    }
}

/// Коэффициенты с. 6–8 методички. Название не задаёт init, отражение или xorout.
#[rustfmt::skip]
pub const VARIANTS: [Variant; 30] = [
    variant(1, "CRC-16-IBM", &[16, 15, 2, 0]),
    variant(2, "CRC-8-CCITT", &[8, 2, 1, 0]),
    variant(3, "CRC-24", &[24, 22, 20, 19, 18, 16, 14, 13, 11, 10, 8, 7, 6, 3, 1, 0]),
    variant(4, "CRC-16-T10-DIF", &[16, 15, 11, 9, 8, 7, 5, 4, 2, 1, 0]),
    variant(5, "CRC-5-USB", &[5, 2, 0]),
    variant(6, "CRC-32C (Castagnoli)", &[32, 28, 27, 26, 25, 23, 22, 20, 19, 18, 14, 13, 11, 10, 9, 8, 6, 0]),
    variant(7, "CRC-10", &[10, 9, 5, 4, 1, 0]),
    variant(8, "CRC-24-Radix-64", &[24, 23, 18, 17, 14, 11, 10, 7, 6, 5, 4, 3, 1, 0]),
    variant(9, "CRC-8-Dallas/Maxim", &[8, 5, 4, 0]),
    variant(10, "CRC-32K (Koopman)", &[32, 30, 29, 28, 26, 20, 19, 17, 16, 15, 11, 10, 7, 6, 4, 2, 1, 0]),
    variant(11, "CRC-15-CAN", &[15, 14, 10, 8, 7, 4, 3, 0]),
    variant(12, "CRC-4-ITU", &[4, 1, 0]),
    variant(13, "CRC-32Q", &[32, 31, 24, 22, 16, 14, 8, 7, 5, 3, 1, 0]),
    variant(14, "CRC-16-CCITT", &[16, 12, 5, 0]),
    variant(15, "CRC-8", &[8, 7, 6, 4, 2, 0]),
    variant(16, "CRC-32-IEEE 802.3", &[32, 26, 23, 22, 16, 12, 11, 10, 8, 7, 5, 4, 2, 1, 0]),
    variant(17, "CRC-6-ITU", &[6, 1, 0]),
    variant(18, "CRC-64-ISO", &[64, 4, 3, 1, 0]),
    variant(19, "CRC-11", &[11, 9, 8, 7, 2, 0]),
    variant(20, "CRC-16-CCITT", &[16, 12, 5, 0]),
    variant(21, "CRC-5-EPC", &[5, 3, 0]),
    variant(22, "CRC-6-ITU", &[6, 1, 0]),
    variant(23, "CRC-16-DNP", &[16, 13, 12, 11, 10, 8, 6, 5, 2, 0]),
    variant(24, "CRC-7", &[7, 3, 0]),
    variant(25, "CRC-8-Dallas/Maxim", &[8, 5, 4, 0]),
    variant(26, "CRC-8-SAE J1850", &[8, 4, 3, 2, 0]),
    // Формула строки 27 начинается с x^32, хотя в названии стоит 30.
    variant(27, "CRC-30 (по формуле)", &[32, 29, 21, 20, 15, 13, 12, 11, 8, 7, 6, 2, 1, 0]),
    variant(28, "CRC-5-ITU", &[5, 4, 2, 0]),
    variant(29, "CRC-12", &[12, 11, 3, 2, 1, 0]),
    variant(30, "CRC-64-ECMA-182", &[64, 62, 57, 55, 54, 53, 52, 47, 46, 45, 40, 39, 38, 37, 35, 33, 32, 31, 29, 27, 24, 23, 22, 21, 19, 17, 13, 12, 10, 9, 7, 4, 1, 0]),
];

/// Дополнительный опыт для № 27 с единственной заменой x^32 на x^30.
pub const CRC30_ALTERNATIVE: Variant = variant(
    27,
    "CRC-30 (по названию)",
    &[30, 29, 21, 20, 15, 13, 12, 11, 8, 7, 6, 2, 1, 0],
);
