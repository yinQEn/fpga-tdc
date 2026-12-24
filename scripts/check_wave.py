"""Audit the DUT outputs in the selected-signal XSim VCD. Python 3, stdlib only."""
from collections import defaultdict
from bisect import bisect_right
from pathlib import Path
import argparse


def read_trace(path):
    names = {}
    last = {}
    events = defaultdict(list)
    now = 0
    ps = False
    with path.open(encoding='ascii', errors='replace') as stream:
        for line in stream:
            line = line.strip()
            if line.replace(' ', '') == '1ps':
                ps = True
            if line.startswith('$var '):
                fields = line.split()
                names[fields[3]] = fields[4]
            elif line.startswith('#'):
                now = int(line[1:])
            elif line and line[0] in 'b01xXzZ':
                if line[0] == 'b':
                    bits, code = line[1:].split()
                else:
                    bits, code = line[0], line[1:]
                if code not in names:
                    continue
                value = None if any(c in 'xXzZ' for c in bits) else int(bits, 2)
                name = names[code]
                if name not in last or value != last[name]:
                    last[name] = value
                    events[name].append((now, value))
    if not ps:
        raise ValueError('Expected a 1 ps VCD timescale')
    return events


def require(ok, label):
    if not ok:
        raise ValueError(label)


def audit(path):
    trace = read_trace(path)
    times = {name: [t for t, v in vs] for name, vs in trace.items()}

    def sample(name, t):
        i = bisect_right(times[name], t) - 1
        require(i >= 0, name + ' missing')
        return trace[name][i][1]

    def edges(name, value=1, since=0):
        return [t for t, v in trace[name] if t >= since and v == value]

    # The independent pin test deliberately sends one late STOP first.
    expired = edges('timeout')
    require(len(expired) == 1, 'expected one timeout')
    begin = expired[0]
    require(edges('timeout', 0, begin) == [begin+5000], 'timeout width')
    late_start = max(t for t in edges('start_signal') if t < begin)
    late_stop = max(t for t in edges('stop_signal') if t < begin)
    require(late_stop-late_start == 256*5000, 'late stimulus')
    require(begin-late_start == 255*5000+57000, 'timeout latency')
    starts = edges('start_signal', since=begin)
    stops = edges('stop_signal', since=begin)
    va = edges('a_valid', since=begin)
    vb = edges('b_valid', since=begin)
    valid = edges('result_valid')
    clear = edges('result_valid', 0, begin)
    require(all(len(events) == 1000 for events in (starts, stops, va, vb, valid, clear)),
            'wrong number of events')
    for i, start in enumerate(starts):
        label = 'pair '+str(i+1)
        interval = stops[i] - start
        ticks, offset = divmod(interval, 5000)
        require(offset == 700 and 0 <= ticks <= 255, label+' stimulus')
        require(va[i]-start == 42000 and vb[i]-va[i] == ticks*5000,
                label+' decoder latency')
        t = valid[i]
        require(t-vb[i] == 15000 and clear[i]-t == 5000, label+' strobe')
        require(sample('coarse_count', t) == ticks, label+' coarse')
        require(sample('start_code', t) == sample('stop_code', t) == 384,
                label+' functional model tap counts')
        require(sample('nominal_ps', t) == ticks*5000, label+' nominal')
        if i < 3:
            print(label, 'stimulus_ps', interval, 'coarse', ticks, 'nominal_ps', ticks*5000)
    print('PASS_VCD 1000 pairs | 1 timeout | functional model only')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('vcd', type=Path)
    audit(parser.parse_args().vcd)
