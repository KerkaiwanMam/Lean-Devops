"""พิมพ์สภาพ network และเครื่องทั้งหมดแบบเรียงลำดับ เพื่อใช้เทียบก่อนและหลัง"""

import json

import boto3

ec2 = boto3.client("ec2")


def canonical(value):
    if isinstance(value, dict):
        return {k: canonical(v) for k, v in sorted(value.items())}
    if isinstance(value, list):
        return sorted((canonical(v) for v in value), key=lambda v: json.dumps(v, sort_keys=True))
    return value


state = {
    "routes": [[t["RouteTableId"], t["Routes"]] for t in ec2.describe_route_tables()["RouteTables"]],
    "acls": [[a["NetworkAclId"], a["Entries"]] for a in ec2.describe_network_acls()["NetworkAcls"]],
    "groups": [
        [g["GroupId"], g["IpPermissions"], g["IpPermissionsEgress"]]
        for g in ec2.describe_security_groups()["SecurityGroups"]
    ],
    "instances": [
        [i["InstanceId"], i["State"]["Name"]]
        for r in ec2.describe_instances()["Reservations"]
        for i in r["Instances"]
    ],
}
print(json.dumps(canonical(state)))
