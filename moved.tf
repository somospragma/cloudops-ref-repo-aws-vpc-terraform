###########################################
######## Flow log: direcciones previas ####
###########################################

# Los recursos del flow log pasaron a tener count (create_flow_log). Estos bloques evitan que Terraform los destruya y
# vuelva a crear en consumidores existentes: el state se mueve de <recurso> a <recurso>[0].

moved {
  from = aws_iam_role.vpc_flow_logs_role
  to   = aws_iam_role.vpc_flow_logs_role[0]
}

moved {
  from = aws_iam_policy.vpc_flow_logs_policy
  to   = aws_iam_policy.vpc_flow_logs_policy[0]
}

moved {
  from = aws_iam_role_policy_attachment.vpc_flow_logs_role_policy_attachment
  to   = aws_iam_role_policy_attachment.vpc_flow_logs_role_policy_attachment[0]
}

moved {
  from = aws_cloudwatch_log_group.vpc_flow_log_group
  to   = aws_cloudwatch_log_group.vpc_flow_log_group[0]
}

moved {
  from = aws_flow_log.vpc_flow_log
  to   = aws_flow_log.vpc_flow_log[0]
}
