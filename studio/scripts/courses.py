#!/usr/bin/env python3
"""Runs courses side by side, and one that failed once more, alone. A course that keeps real time can fail because the Mac was busy with the
others; what fails alone as well is wrong. Every second try is printed with what was wrong in the first, so nothing is hidden.

    scripts/courses.py      tries this file itself
"""
import concurrent.futures


def run(courses, one, at_once, say=print):
    """courses: (name, what `one` gets). `one` gives a list of what was wrong. Gives how many failed twice."""
    def told(bad):
        return "".join("\n         " + b for b in bad)
    first, again, wrong = {}, [], 0
    with concurrent.futures.ThreadPoolExecutor(at_once) as pool:
        for (name, how), bad in zip(courses, pool.map(lambda c: one(*c[1]), courses)):
            if bad:
                again.append((name, how, bad))
                say("again   " + name + ": it failed beside the others and is repeated alone. The first time:" + told(bad))
            else:
                say("ok      " + name)
    for name, how, was in again:
        bad = one(*how)
        wrong += bool(bad)
        say(("WRONG   " + name + ", twice. The second time, alone:" + told(bad)) if bad else "ok      " + name + ", the second time, alone")
    say(f"{len(courses) - wrong} of {len(courses)} courses good" + (f", {len(again) - wrong} of them only the second time" if len(again) > wrong else ""))
    return wrong


if __name__ == "__main__":
    tries, said = {}, []

    def one(name, fails):
        tries[name] = tries.get(name, 0) + 1
        return [f"{name} went wrong"] if tries[name] <= fails else []
    wrong = run([("good", ("good", 0)), ("by chance", ("by chance", 1)), ("broken", ("broken", 9))], one, 3, said.append)
    text = "\n".join(said)
    assert tries == {"good": 1, "by chance": 2, "broken": 2}, tries
    assert wrong == 1 and "WRONG   broken, twice" in text and "ok      by chance, the second time, alone" in text, text
    assert "again   by chance" in text and text.count("by chance went wrong") == 1 and text.count("broken went wrong") == 2, text
    assert text.endswith("2 of 3 courses good, 1 of them only the second time"), text
    print("ok      a course that failed is repeated once, alone, and says so; one that fails twice is wrong")
