"""Independent UART wire-format oracle. Does not execute or validate RTL."""
import argparse


def encode(byte, parity=1, stops=1):
    if not 0 <= byte <= 255 or parity not in (0, 1, 2) or stops not in (1, 2):
        raise ValueError('invalid UART configuration')
    bits = [0] + [(byte >> i) & 1 for i in range(8)]
    if parity:
        bits.append((sum(bits[1:]) % 2) ^ (parity == 2))
    return bits + [1] * stops


def decode(bits, parity=1, stops=1):
    if len(bits) != 9 + bool(parity) + stops or bits[0] != 0:
        raise ValueError('invalid frame length or start')
    value = sum(bit << i for i, bit in enumerate(bits[1:9]))
    pe = bool(parity and (sum(bits[1:10]) % 2 != (parity == 2)))
    fe = any(bit != 1 for bit in bits[9 + bool(parity):])
    return value, pe, fe


def run_checks():
    clean = parity_faults = stop_faults = combined = 0
    for parity in range(3):
        for stops in (1, 2):
            for byte in range(256):
                frame = encode(byte, parity, stops)
                assert decode(frame, parity, stops) == (byte, False, False)
                clean += 1
                if parity:
                    corrupt = frame.copy(); corrupt[9] ^= 1
                    assert decode(corrupt, parity, stops) == (byte, True, False)
                    parity_faults += 1
                for j in range(stops):
                    corrupt = frame.copy(); corrupt[9 + bool(parity) + j] = 0
                    assert decode(corrupt, parity, stops) == (byte, False, True)
                    stop_faults += 1
                    if parity:
                        corrupt[9] ^= 1
                        assert decode(corrupt, parity, stops) == (byte, True, True)
                        combined += 1
    assert encode(0xA7, 1, 1) == [0, 1, 1, 1, 0, 0, 1, 0, 1, 1, 1]
    print(f'PASS reference model: {clean} clean + {parity_faults} parity + {stop_faults} stop + {combined} combined = {clean+parity_faults+stop_faults+combined} cases')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--test', action='store_true')
    parser.add_argument('--byte', type=lambda value: int(value, 0), default=0xA7)
    parser.add_argument('--parity', choices=(0, 1, 2), type=int, default=1)
    parser.add_argument('--stops', choices=(1, 2), type=int, default=1)
    args = parser.parse_args()
    if args.test:
        run_checks()
    else:
        print('Wire order:', ' '.join(map(str, encode(args.byte, args.parity, args.stops))))
