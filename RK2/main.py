import random as rd

Variant = 6

Group = 36
rd.seed(Variant+Group+754333425)

Numbers_of_problems = [rd.sample(range(8),1)[0]+1, rd.sample(range(8),1)[0]+1]
print(Numbers_of_problems)
