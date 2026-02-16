

We consider the following two-stage stochastic programming model:
$$
\min_{x \in X} \quad & f(x) + \mathbb{E}(q(x, \xi))\\
\mbox{s.t.} \quad & q(x, \xi_\omega) = M \mbox{ if } \xi_\omega \mbox{ is an outlier }; Q(x, \xi_\omega) \mbox{ otherwise }\\
& \xi_\omega \mbox{ is an outlier if } Q(x, \xi_\omega) \geq 3 [VaR_{75\%}(Q(x,\xi)) - VaR_{25\%}(Q(x,\xi))]
$$
where
$$
Q(x, \xi_\omega) =\min\{ g(y) \mid T_\omega x + B_\omega y_\omega \ge h_\omega, y_\omega \ge 0\}
$$


### **Variables**

- First-stage decision $x$
- Recourse decision $y_\omega$
- Two quantiles $z_{25},z_{75}$  and IQR $\tau$
- Auxiliary binary variables:
  - $o_\omega=1$ if $\xi_\omega$ is an outlier
  - $a^{25}_\omega=1$ if $Q_\omega \le z_{25}$
  - $a^{75}_\omega=1$ if $Q_\omega \le z_{75}$
  - $b^{25}_\omega=1$ if $Q_\omega \ge z_{25}$
  - $b^{75}_\omega=1$ if $Q_\omega \ge z_{75}$

### **Fixed Parameters**

- $k_{25}=\lceil 0.25N\rceil$ and  $k_{75}=\lceil 0.75N\rceil$
- $\varepsilon>0$

### **Objective Function**

$\min\ f(x)+\frac1N\sum_{\omega=1}^N q_\omega$

### **Constraints**

**(A) Constraints for the second-stage problems**

$\begin{aligned} & T_\omega x + B_\omega y_\omega \ge h_\omega& \forall\omega\\ & y_\omega \ge 0& \forall\omega\\ & Q_\omega = c_\omega^\top y_\omega& \forall\omega \end{aligned}$



**(B) decision-dependent quantiles** $z_{25}$

$\begin{aligned} & Q_\omega \le z_{25} + U_Q(1-a^{25}_\omega)& \forall\omega\\ & \sum_{\omega=1}^N a^{25}_\omega \ge k_{25}\\[1mm] & Q_\omega \ge z_{25} - U_Q(1-b^{25}_\omega)& \forall\omega\\ & \sum_{\omega=1}^N b^{25}_\omega \ge N-k_{25}+1 \end{aligned}$



**(C) decision-dependent quantiles** $z_{75}$ 

$\begin{aligned} & Q_\omega \le z_{75} + U_Q(1-a^{75}_\omega)& \forall\omega\\ & \sum_{\omega=1}^N a^{75}_\omega \ge k_{75}\\[1mm] & Q_\omega \ge z_{75} - U_Q(1-b^{75}_\omega)& \forall\omega\\ & \sum_{\omega=1}^N b^{75}_\omega \ge N-k_{75}+1 \end{aligned}$



**(D) outlier**: Let $\tau = 3(z_{75}-z_{25})$ with $o_\omega=1 \iff Q_\omega \ge \tau$

$\begin{aligned} & Q_\omega - \tau \ge -U_Q(1-o_\omega)& \forall\omega\\ & Q_\omega - \tau \le U_Q o_\omega - \varepsilon& \forall\omega \end{aligned}$



**(E)** $q_\omega = M$ **if it is an outlier**

$\begin{aligned} & q_\omega \le Q_\omega + U_Q o_\omega& \forall\omega\\ & q_\omega \ge Q_\omega - U_Q o_\omega& \forall\omega\\ & q_\omega \le M + U_Q(1-o_\omega)& \forall\omega\\ & q_\omega \ge M - U_Q(1-o_\omega)& \forall\omega \end{aligned}$



