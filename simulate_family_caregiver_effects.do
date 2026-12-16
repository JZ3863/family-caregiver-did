* Install once if needed
* net install did_multiplegt_stat, from("https://raw.githubusercontent.com/chaisemartinPackages/did_multiplegt_stat/main/STATA") replace

clear
set seed 12345

* Treatment timing by cohort
* A missing start means never treated.
* An end wave is the first wave with treatment off.
input byte cohort byte adl_start byte adl_end byte care_start byte care_end
1  . . . .
2  2 . . .
3  2 . 3 .
4  3 8 . .
5  3 8 5 8
6  4 . . .
7  4 . 6 .
8  5 9 . .
9  5 . 7 9
10 7 . 9 .
end

* Create 100 respondents per cohort and 10 waves per respondent
expand 100
bys cohort: g int id = 100 * (cohort - 1) + _n
g byte profile = mod(37 * mod(id - 1, 100) + 13 * (cohort - 1), 100)
expand 10
bys id: g byte wave = _n

g byte adl = wave >= adl_start & wave < adl_end
g byte caregiving = wave >= care_start & wave < care_end

* Covariates
g byte age = 55 + mod(11 * profile, 25) + 2 * (wave - 1)
g byte sex = mod(profile, 2)
la def sex_lbl 0 "Male" 1 "Female"
la val sex sex_lbl
g long income = 18000 + 500 * mod(13 * profile, 81) ///
    + 450 * (wave - 1) + 350 * (mod(profile + 2 * wave, 5) - 2)
g byte education = 10 + mod(floor(profile / 2), 9)

* Cognition score with true effects of -3 for ADL and +2 for caregiving
g byte cognition = 24 - floor((age - 55) / 7) + sex + (income >= 35000) ///
    + (education >= 15) + mod(profile + 3 * wave, 5) - 2 ///
    - 3 * adl + 2 * caregiving

* Add random variation so wave-pair estimates can differ
isid id wave, sort
g byte cognition_sim = cognition + floor(5 * runiform()) - 2
drop profile

assert _N == 10000
assert caregiving <= adl
assert adl_start < care_start if !mi(care_start)
assert inrange(cognition_sim, 0, 30)
xtset id wave

* 1. ADL without accounting for caregiving
did_multiplegt_stat cognition_sim id wave adl, ///
    estimator(was) exact_match controls(age sex income education) ///
    disaggregate graph_off

* 2. Family effect, holding caregiving fixed
did_multiplegt_stat cognition_sim id wave adl, ///
    estimator(was) exact_match controls(age sex income education) ///
    other_treatments(caregiving) disaggregate graph_off

* 3. Caregiver effect, holding ADL fixed
did_multiplegt_stat cognition_sim id wave caregiving, ///
    estimator(was) exact_match controls(age sex income education) ///
    other_treatments(adl) disaggregate graph_off