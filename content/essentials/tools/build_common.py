"""Shared helpers for building OP Essentials decks."""
import json, os

TODAY = '2026-11-29'
ALL = ['sipahi', 'daroga', 'ntpc', 'sscgd', 'agniveer']

KITS = {
    'maths': ('गणित', 'Maths'),
    'reasoning': ('तर्कशक्ति', 'Reasoning'),
    'english': ('अंग्रेज़ी', 'English'),
    'hindi': ('हिंदी', 'Hindi'),
    'science': ('सामान्य विज्ञान', 'General Science'),
    'gk': ('स्थैतिक सामान्य ज्ञान', 'Static GK'),
    'bihar': ('बिहार सामान्य ज्ञान', 'Bihar GK'),
    'polity': ('राजव्यवस्था', 'Polity'),
    'geography': ('भूगोल', 'Geography'),
    'history': ('इतिहास', 'History'),
    'computer': ('कंप्यूटर', 'Computer'),
}


def kit_id(subject):
    return f'{subject}-essential-kit'


class Deck:
    def __init__(self, id, subject, title_hi, title_en, level, exams, why_hi, priority, mode,
                 source=None, note_hi=None):
        assert subject in KITS, subject
        kh, ke = KITS[subject]
        self.d = dict(id=id, kit=kit_id(subject), kit_name_hi=f'{kh} Essential Kit',
                      kit_name_en=f'{ke} Essential Kit', subject=subject,
                      title_hi=title_hi, title_en=title_en, level=level, exams=exams,
                      why_hi=why_hi, priority=priority, mode=mode, source=source, cards=[])
        if note_hi:
            self.d['note_hi'] = note_hi
        self.n = 0

    def card(self, front_hi, back_hi, front_en=None, back_en=None, tags=None, source=None,
             changeable=False, checked_on=None, calc=None, **extra):
        self.n += 1
        c = dict(id=f"{self.d['id']}-{self.n:03d}", front_hi=front_hi, back_hi=back_hi,
                 front_en=front_en, back_en=back_en, tags=tags or [],
                 source=source or self.d['source'], changeable=changeable,
                 checked_on=(checked_on or TODAY) if changeable else checked_on)
        if calc is not None:
            c['calc'] = calc
            c['computed'] = True
        c.update(extra)
        self.d['cards'].append(c)
        return c

    def out(self):
        return self.d
