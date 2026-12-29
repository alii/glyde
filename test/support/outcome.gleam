import glyde/rest/headers

pub fn outcome(
  status status: Int,
  headers sent: List(#(String, String)),
  body body: String,
) -> headers.Outcome {
  headers.outcome(status:, headers: sent, body: <<body:utf8>>)
}
