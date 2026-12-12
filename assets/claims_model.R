# Claim frequency and severity GLMs on Australian vehicle insurance data
# install.packages("insuranceData")
library(insuranceData)
data(dataCar)
d <- dataCar
d$agecat <- factor(d$agecat)
d$veh_age <- factor(d$veh_age)

set.seed(1)
test <- sample(nrow(d), 0.2 * nrow(d))
train <- d[-test, ]
hold <- d[test, ]

# Frequency model
freq <- glm(numclaims ~ agecat + veh_age + area + gender + offset(log(exposure)),
            family = poisson(link = "log"), data = train)

# Severity model
claims <- subset(train, numclaims > 0)
claims$avg <- claims$claimcst0 / claims$numclaims
sev <- glm(avg ~ agecat + veh_age + area + gender,
           family = Gamma(link = "log"), weights = numclaims, data = claims)

summary(freq)
summary(sev)
cat("Dispersion:", sum(residuals(freq, "pearson")^2) / freq$df.residual, "\n")

# Check predictions on test data
hold$pred <- predict(freq, hold, type = "response") * predict(sev, hold, type = "response")
cat("Predicted / actual:", sum(hold$pred) / sum(hold$claimcst0), "\n")

# Compare with negative binomial
nb <- MASS::glm.nb(numclaims ~ agecat + veh_age + area + gender +
                     offset(log(exposure)), data = train)
AIC(freq, nb)

# Group policies into risk deciles
hold$decile <- cut(rank(hold$pred / hold$exposure, ties.method = "first"),
                   10, labels = FALSE)
tab <- aggregate(cbind(pred, claimcst0) ~ decile, data = hold, sum)
print(tab)
barplot(t(as.matrix(tab[, 2:3])), beside = TRUE, names.arg = tab$decile,
        legend.text = c("Predicted", "Actual"), xlab = "Risk decile")

hold$pred <- predict(nb, hold, type = "response") *
  predict(sev, hold, type = "response")
hold$decile <- cut(rank(hold$pred / hold$exposure, ties.method = "first"),
                   10, labels = FALSE)
tab <- aggregate(cbind(pred, claimcst0, exposure) ~ decile, data = hold, sum)
rates <- t(as.matrix(tab[, c("pred", "claimcst0")] / tab$exposure))
barplot(rates, beside = TRUE, names.arg = tab$decile,
        legend.text = c("Predicted", "Actual"),
        args.legend = list(x = "topleft"),
        xlab = "Risk decile", ylab = "Cost per policy-year")
cat("Predicted / actual:", sum(hold$pred) / sum(hold$claimcst0), "\n")
