
module.exports = {
    ALGORITHM: "aes-256-gcm",

    KEY_LENGTH: 32,
    IV_LENGTH: 12,
    SALT_LENGTH: 16,
    AUTH_TAG_LENGTH: 16,

    PARTS: 4,

    SCRYPT: {
        N: 32768,
        r: 8,
        p: 1,
        maxmem: 64 * 1024 * 1024
    }
};
